import AVFoundation
import CoreImage
import ImageIO
import UIKit

/// Runs the camera at 1920x1080 / 30 fps and hands back upright, mirrored (for the front
/// camera) frames with the time each one was taken. Finding bodies in them is the caller's job.
final class CameraManager: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, AVCapturePhotoCaptureDelegate {
    let session = AVCaptureSession()
    private let output = AVCaptureVideoDataOutput()
    private let photoOutput = AVCapturePhotoOutput()
    private var photoHandler: ((CGImage?) -> Void)?
    /// The unique ID of the photo settings being waited on, so a late answer (or the timeout)
    /// for an old photo can't answer a newer one, and each caller is answered exactly once.
    /// Only touched on the session queue, like `photoHandler`.
    private var photoToken: Int64 = 0
    /// About 12 MP: the still size for staging and play. The camera's biggest is kept for profile pictures.
    private var standardPhotoDimensions = CMVideoDimensions(width: 0, height: 0)
    /// Longest side to decode the pending still at.
    private var photoMaxSide = 4096
    private weak var activeDevice: AVCaptureDevice?
    private var mirrorPhotos = false
    private let sessionQueue = DispatchQueue(label: "jomsnap.session")
    private let videoQueue = DispatchQueue(label: "jomsnap.video", qos: .userInteractive)
    private var input: AVCaptureDeviceInput?
    private var rotationCoordinator: AVCaptureDevice.RotationCoordinator?
    private var rotationObservation: NSKeyValueObservation?
    private let ciContext = CIContext(options: [.cacheIntermediates: false])
    /// True while a frame is on its way to `onFrame` and hasn't been handed over yet. Set on the
    /// video queue and cleared on the main queue, so a lock guards it.
    private let frameLock = NSLock()
    private var frameWaiting = false
    /// Whether the engine wants the camera on, and how it was last set up, so an interruption or
    /// a media-services reset can put the same picture back without the engine asking again.
    /// Only touched on the session queue.
    private var wantsRunning = false
    private var lastChoice: CameraChoice?
    private var lastMirror = false
    private var sessionObservers: [NSObjectProtocol] = []

    /// Called on the main queue with each frame and when it was taken, in CACurrentMediaTime
    /// seconds. Only the newest frame is ever waiting: while one is still on its way, newer
    /// frames are dropped instead of piling up behind it and arriving late.
    var onFrame: ((CGImage, Double) -> Void)?
    /// Called on the main queue when the camera is interrupted (a phone call, another app taking
    /// it): false when the interruption starts, true when it ends and the picture is back.
    var onInterruption: ((Bool) -> Void)?
    /// Called on the main queue when the session hit an error it couldn't fix itself; frames may
    /// have stopped, so the engine may want to start the camera again or tell the players.
    var onRuntimeError: (() -> Void)?
    /// The camera's own heat and power pressure (serious or worse means it may soon slow down or stop).
    var onPressure: ((AVCaptureDevice.SystemPressureState.Level) -> Void)?
    private var pressureObservation: NSKeyValueObservation?
    /// 30, or 24 while the phone is hot.
    private var targetFPS: Int32 = 30

    /// -1 = follow the device; otherwise a fixed rotation in degrees.
    private var fixedRotation: CGFloat?
    /// The rotation last applied, so the log only notes real changes.
    private var appliedAngle: CGFloat = -1

    override init() {
        super.init()
        // Interruptions and session errors would otherwise look like the picture simply freezing.
        let center = NotificationCenter.default
        sessionObservers.append(center.addObserver(forName: AVCaptureSession.wasInterruptedNotification,
                                                   object: session, queue: .main) { [weak self] _ in
            self?.onInterruption?(false)
        })
        sessionObservers.append(center.addObserver(forName: AVCaptureSession.interruptionEndedNotification,
                                                   object: session, queue: .main) { [weak self] _ in
            guard let self else { return }
            Diagnostics.log("Camera interruption ended")
            // The session doesn't always restart itself after an interruption.
            self.sessionQueue.async {
                if self.wantsRunning, self.input != nil, !self.session.isRunning { self.session.startRunning() }
            }
            self.onInterruption?(true)
        })
        sessionObservers.append(center.addObserver(forName: AVCaptureSession.runtimeErrorNotification,
                                                   object: session, queue: .main) { [weak self] note in
            self?.handleRuntimeError(note)
        })
    }

    /// A media-services reset (the system's camera service restarted) throws away the session's
    /// setup, but putting it back is camera-local: rebuild the same picture and carry on. Any
    /// other error is the engine's to deal with.
    private func handleRuntimeError(_ note: Notification) {
        let error = note.userInfo?[AVCaptureSessionErrorKey] as? NSError
        Diagnostics.log("Camera session error: \(error?.localizedDescription ?? "unknown")")
        guard error?.code == AVError.Code.mediaServicesWereReset.rawValue else {
            onRuntimeError?()
            return
        }
        sessionQueue.async {
            guard self.wantsRunning, let choice = self.lastChoice else { return }
            if self.session.isRunning { self.session.stopRunning() }
            if self.configure(choice: choice, mirror: self.lastMirror) {
                self.session.startRunning()
                Diagnostics.log("Camera restarted after a media-services reset")
            } else {
                DispatchQueue.main.async { self.onRuntimeError?() }
            }
        }
    }

    /// Turns the camera on. False when it couldn't be opened (no permission, no such camera), so
    /// the engine can say so instead of playing on a picture that will never arrive. The setup
    /// itself still happens on the session queue; this waits for its answer. Call from the main
    /// queue, never from the session queue.
    @discardableResult
    func start(_ choice: CameraChoice, mirror: Bool, rotation: Int) -> Bool {
        Diagnostics.log("Camera on: \(choice.rawValue), mirror \(mirror), rotation \(rotation < 0 ? "auto" : "\(rotation)")")
        return sessionQueue.sync {
            wantsRunning = true
            lastChoice = choice
            lastMirror = mirror
            fixedRotation = rotation >= 0 ? CGFloat(rotation) : nil
            if configure(choice: choice, mirror: mirror) {
                if !session.isRunning { session.startRunning() }
                return true
            }
            if session.isRunning {
                // No picture to show: stop rather than leave a running session showing black,
                // so the failure is visible instead of silent.
                session.stopRunning()
            }
            return false
        }
    }

    func stop() {
        Diagnostics.log("Camera off")
        sessionQueue.async {
            self.wantsRunning = false
            if self.session.isRunning { self.session.stopRunning() }
        }
    }

    private func device(for choice: CameraChoice) -> AVCaptureDevice? {
        switch choice {
        case .front:
            return AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front)
        case .back:
            return AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back)
        case .ultraWide:
            return AVCaptureDevice.default(.builtInUltraWideCamera, for: .video, position: .back)
                ?? AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back)
        }
    }

    /// Sets the session up for this camera. False when there's no picture to be had (permission
    /// refused, no such camera, the session won't take the input), so the caller can say so
    /// instead of starting a session that only shows black.
    @discardableResult
    func configure(choice: CameraChoice, mirror: Bool) -> Bool {
        session.beginConfiguration()
        // No session preset: the 1080p activeFormat chosen below decides the size (setting it moves the session
        // to .inputPriority anyway).

        if let input { session.removeInput(input); self.input = nil }
        // Permission refused means no picture ever arrives. Not asked yet is fine: the engine asks
        // before starting, and a yes lets the session run.
        let permission = AVCaptureDevice.authorizationStatus(for: .video)
        guard permission == .authorized || permission == .notDetermined,
              let device = device(for: choice) ?? AVCaptureDevice.default(for: .video),
              let newInput = try? AVCaptureDeviceInput(device: device),
              session.canAddInput(newInput) else {
            session.commitConfiguration()
            Diagnostics.log("Camera could not be opened")
            return false
        }
        session.addInput(newInput)
        input = newInput
        activeDevice = device
        Diagnostics.log("Camera opened: \(Diagnostics.describe(device))")
        pressureObservation = device.observe(\.systemPressureState, options: [.initial, .new]) { [weak self] d, _ in
            self?.onPressure?(d.systemPressureState.level)
        }

        // Prefer a 1080p video format that can also take full-resolution stills (for sharp face portraits).
        func photoArea(_ f: AVCaptureDevice.Format) -> Int32 {
            f.supportedMaxPhotoDimensions.map { $0.width * $0.height }.max() ?? 0
        }
        let candidates = device.formats.filter { f in
            let d = CMVideoFormatDescriptionGetDimensions(f.formatDescription)
            return d.width == 1920 && d.height == 1080 && f.videoSupportedFrameRateRanges.contains { $0.maxFrameRate >= 30 }
        }
        if let best = candidates.max(by: { photoArea($0) < photoArea($1) }) {
            do {
                try device.lockForConfiguration()
                device.activeFormat = best
                device.unlockForConfiguration()
            } catch {}
        }

        if !session.outputs.contains(output) {
            output.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
            output.alwaysDiscardsLateVideoFrames = true
            output.setSampleBufferDelegate(self, queue: videoQueue)
            // Without the video output no frames would ever arrive, which is a failure too.
            guard session.canAddOutput(output) else {
                session.commitConfiguration()
                Diagnostics.log("Camera could not be opened")
                return false
            }
            session.addOutput(output)
        }

        if !session.outputs.contains(photoOutput), session.canAddOutput(photoOutput) {
            session.addOutput(photoOutput)
        }
        let dims = device.activeFormat.supportedMaxPhotoDimensions
        func area(_ d: CMVideoDimensions) -> Int { Int(d.width) * Int(d.height) }
        if let biggest = dims.max(by: { area($0) < area($1) }) {
            photoOutput.maxPhotoDimensions = biggest
            // A 48 MP still is about 190 MB decoded; 12 MP is plenty for faces during staging and play.
            let twelve = dims.filter { area($0) <= 12_600_000 }
            standardPhotoDimensions = twelve.max(by: { area($0) < area($1) }) ?? biggest
        }
        mirrorPhotos = mirror
        if let pc = photoOutput.connection(with: .video), pc.isVideoMirroringSupported {
            pc.automaticallyAdjustsVideoMirroring = false
            pc.isVideoMirrored = mirror
        }

        applyFrameRate(device)

        if let conn = output.connection(with: .video), conn.isVideoMirroringSupported {
            conn.automaticallyAdjustsVideoMirroring = false
            conn.isVideoMirrored = mirror
        }
        session.commitConfiguration()

        let coordinator = AVCaptureDevice.RotationCoordinator(device: device, previewLayer: nil)
        rotationCoordinator = coordinator
        applyRotation(coordinator.videoRotationAngleForHorizonLevelCapture)
        rotationObservation = coordinator.observe(\.videoRotationAngleForHorizonLevelCapture, options: [.new]) { [weak self] c, _ in
            let angle = c.videoRotationAngleForHorizonLevelCapture
            self?.sessionQueue.async { self?.applyRotation(angle) }
        }
        return true
    }

    private func applyRotation(_ auto: CGFloat) {
        let angle = fixedRotation ?? auto
        if angle != appliedAngle {
            appliedAngle = angle
            Diagnostics.log(String(format: "Camera picture turned to %.0f degrees", angle))
        }
        if let pc = photoOutput.connection(with: .video), pc.isVideoRotationAngleSupported(angle) {
            pc.videoRotationAngle = angle
        }
        guard let conn = output.connection(with: .video), conn.isVideoRotationAngleSupported(angle) else { return }
        conn.videoRotationAngle = angle
    }

    // MARK: Full-resolution stills (for face portraits)

    /// Takes one still, upright and mirrored like the video, at full size so face crops stay sharp. Stills
    /// for staging and play are about 12 MP; `largest` asks for the camera's biggest, for profile pictures.
    /// Calls back on a background queue.
    func capturePhoto(largest: Bool = false, _ done: @escaping (CGImage?) -> Void) {
        sessionQueue.async {
            guard self.photoHandler == nil, self.session.isRunning, self.session.outputs.contains(self.photoOutput) else {
                done(nil)
                return
            }
            // Asking for a photo while the camera has no live picture (the iPhone Duo moving between its
            // screens, the camera being switched or interrupted) raises an exception that ends the app.
            guard let connection = self.photoOutput.connection(with: .video), connection.isActive, connection.isEnabled else {
                Diagnostics.log("Photo skipped: the camera had no live picture")
                done(nil)
                return
            }
            self.photoHandler = done
            let settings = AVCapturePhotoSettings()
            let standard = self.standardPhotoDimensions
            settings.maxPhotoDimensions = largest || standard.width == 0 ? self.photoOutput.maxPhotoDimensions : standard
            // Profile pictures: up to about 27 MP decoded (6048 px), which still gives a large face crop.
            self.photoMaxSide = largest ? 6048 : 4096
            settings.flashMode = .off
            settings.photoQualityPrioritization = .balanced
            self.photoToken = settings.uniqueID
            let token = self.photoToken
            self.photoOutput.capturePhoto(with: settings, delegate: self)
            // If the capture never answers (an interruption can swallow it), the caller would wait
            // forever and every later photo would be turned away. Give up after five seconds.
            self.sessionQueue.asyncAfter(deadline: .now() + 5) { [weak self] in
                guard let self, self.photoToken == token, self.photoHandler != nil else { return }
                Diagnostics.log("Photo timed out")
                self.finishPhoto(token: token, data: nil)
            }
        }
    }

    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        let data = error == nil ? photo.fileDataRepresentation() : nil
        let token = photo.resolvedSettings.uniqueID
        sessionQueue.async { self.finishPhoto(token: token, data: data) }
    }

    /// A capture can fail before there's a photo to process (the camera was interrupted, say);
    /// without this the caller would wait forever and no later photo could be taken.
    func photoOutput(_ output: AVCapturePhotoOutput, didFinishCaptureFor resolvedSettings: AVCaptureResolvedPhotoSettings, error: Error?) {
        guard let error else { return }  // A good capture was already answered above.
        let token = resolvedSettings.uniqueID
        sessionQueue.async {
            Diagnostics.log("Photo failed: \(error.localizedDescription)")
            self.finishPhoto(token: token, data: nil)
        }
    }

    /// Answers the waiting caller, once: whichever of success, failure or the timeout gets here
    /// first wins, and a late answer for an older photo (a different token) is ignored.
    /// Session queue only, so the check and the clearing can't race.
    private func finishPhoto(token: Int64, data: Data?) {
        guard token == photoToken, let handler = photoHandler else { return }
        photoHandler = nil
        let maxSide = photoMaxSide
        DispatchQueue.global(qos: .userInitiated).async {
            handler(data.flatMap { Self.decodeUpright($0, maxSide: maxSide) })
        }
    }

    /// Decodes a still at full size (up to `maxSide`), applying its orientation (rotation and mirroring) with
    /// ImageIO in one step, instead of decoding and then redrawing the whole picture.
    private static func decodeUpright(_ data: Data, maxSide: Int) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxSide,
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }

    private func applyFrameRate(_ device: AVCaptureDevice) {
        do {
            try device.lockForConfiguration()
            let rate = Double(targetFPS)
            let fps = CMTime(value: 1, timescale: targetFPS)
            let supported = device.activeFormat.videoSupportedFrameRateRanges.contains { $0.minFrameRate <= rate && $0.maxFrameRate >= rate }
            if supported {
                device.activeVideoMinFrameDuration = fps
                device.activeVideoMaxFrameDuration = fps
            }
            device.unlockForConfiguration()
        } catch {}
    }

    /// 24 fps while the phone is hot (less heat from the camera and the pose tracking), 30 otherwise.
    func setCoolDown(_ on: Bool) {
        sessionQueue.async {
            let fps: Int32 = on ? 24 : 30
            guard fps != self.targetFPS else { return }
            self.targetFPS = fps
            if let device = self.activeDevice { self.applyFrameRate(device) }
        }
    }

    // MARK: Exposure during rounds

    /// During rounds, caps the exposure time so fast hands and feet don't smear (Vision drops blurry joints).
    /// Auto exposure stays on; it raises the gain instead. Back to normal between rounds.
    func setFastShutter(_ on: Bool) {
        sessionQueue.async {
            guard let device = self.activeDevice else { return }
            do {
                try device.lockForConfiguration()
                // The cap only applies (and may only be set) in an auto exposure mode.
                if device.isExposureModeSupported(.continuousAutoExposure) { device.exposureMode = .continuousAutoExposure }
                if on {
                    let f = device.activeFormat
                    var cap = CMTime(value: 1, timescale: 120)
                    if CMTimeCompare(cap, f.minExposureDuration) < 0 { cap = f.minExposureDuration }
                    if CMTimeCompare(cap, f.maxExposureDuration) > 0 { cap = f.maxExposureDuration }
                    device.activeMaxExposureDuration = cap
                } else {
                    device.activeMaxExposureDuration = .invalid
                }
                device.unlockForConfiguration()
            } catch {}
        }
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }

        // Latest-frame mailbox: if the last frame is still on its way to the main queue, drop
        // this one. Queueing frames up would only make the game judge where people were, late.
        frameLock.lock()
        if frameWaiting {
            frameLock.unlock()
            return
        }
        frameWaiting = true
        frameLock.unlock()

        let ci = CIImage(cvPixelBuffer: pixelBuffer)
        guard let cg = ciContext.createCGImage(ci, from: ci.extent) else {
            frameLock.lock()
            frameWaiting = false
            frameLock.unlock()
            return
        }
        let taken = Self.captureTime(sampleBuffer)
        // Handed over on the main queue, and the mailbox only frees up once that has happened,
        // so a busy main thread drops frames here instead of building a backlog of stale ones.
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.onFrame?(cg, taken)
            self.frameLock.lock()
            self.frameWaiting = false
            self.frameLock.unlock()
        }
    }

    /// When the frame was taken, in CACurrentMediaTime seconds. Camera sample buffers are
    /// stamped on the host time clock, the same clock CACurrentMediaTime reads, so the stamp
    /// can be used as it is. If it's missing, fall back to now: when the frame reached us,
    /// a little after it was taken, but better than no time at all.
    private static func captureTime(_ sampleBuffer: CMSampleBuffer) -> Double {
        let pts = CMSampleBufferGetPresentationTimeStamp(sampleBuffer)
        return pts.isValid && pts.seconds.isFinite ? pts.seconds : CACurrentMediaTime()
    }
}
