import AVFoundation
import CoreImage
import QuartzCore
import Vision
import UIKit

/// Runs the camera at 1280x720 / 30 fps, tracks bodies on every frame and hands
/// back an upright, mirrored (for the front camera) image with poses in the same coordinates.
final class CameraManager: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, AVCapturePhotoCaptureDelegate {
    let session = AVCaptureSession()
    private let output = AVCaptureVideoDataOutput()
    private let photoOutput = AVCapturePhotoOutput()
    private var photoHandler: ((CGImage?) -> Void)?
    /// Invalidates a photo capture timeout once the capture has answered. Session-queue confined.
    private var photoGeneration = 0
    private let sessionQueue = DispatchQueue(label: "jomsnap.session")
    private let videoQueue = DispatchQueue(label: "jomsnap.video", qos: .userInteractive)
    private var input: AVCaptureDeviceInput?
    private var rotationCoordinator: AVCaptureDevice.RotationCoordinator?
    private var rotationObservation: NSKeyValueObservation?
    private let ciContext = CIContext(options: [.cacheIntermediates: false])
    private let poseRequest = VNDetectHumanBodyPoseRequest()
    private var frameCount = 0

    /// Called on the video queue: frame image, poses, a light level (0...1) every 15 frames,
    /// and the capture time. The receiver must call the completion when it has consumed the
    /// frame; until then newer frames are dropped instead of queueing up behind it.
    var onFrame: ((CGImage, [Pose], Double?, Double, @escaping () -> Void) -> Void)?
    /// Session interrupted (true) or interruption ended (false). Called on an arbitrary queue.
    var onInterruption: ((Bool) -> Void)?
    /// The session hit a runtime error and was restarted. Called on an arbitrary queue.
    var onSessionError: (() -> Void)?

    private let frameLock = NSLock()
    private var frameInFlight = false

    override init() {
        super.init()
        let center = NotificationCenter.default
        center.addObserver(forName: AVCaptureSession.wasInterruptedNotification, object: session, queue: nil) { [weak self] _ in
            self?.onInterruption?(true)
        }
        center.addObserver(forName: AVCaptureSession.interruptionEndedNotification, object: session, queue: nil) { [weak self] _ in
            self?.resume()
            self?.onInterruption?(false)
        }
        center.addObserver(forName: AVCaptureSession.runtimeErrorNotification, object: session, queue: nil) { [weak self] _ in
            self?.resume()
            self?.onSessionError?()
        }
    }

    /// Restarts the session if it stopped (interruption, runtime error, backgrounding).
    func resume() {
        sessionQueue.async {
            if !self.session.isRunning { self.session.startRunning() }
        }
    }

    private func acquireFrame() -> Bool {
        frameLock.lock()
        defer { frameLock.unlock() }
        if frameInFlight { return false }
        frameInFlight = true
        return true
    }

    private func releaseFrame() {
        frameLock.lock()
        frameInFlight = false
        frameLock.unlock()
    }

    /// -1 = follow the device; otherwise a fixed rotation in degrees.
    private var fixedRotation: CGFloat?

    func start(_ choice: CameraChoice, mirror: Bool, rotation: Int) {
        sessionQueue.async {
            self.fixedRotation = rotation >= 0 ? CGFloat(rotation) : nil
            self.configure(choice: choice, mirror: mirror)
            if !self.session.isRunning { self.session.startRunning() }
        }
    }

    func stop() {
        sessionQueue.async { if self.session.isRunning { self.session.stopRunning() } }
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

    private func configure(choice: CameraChoice, mirror: Bool) {
        session.beginConfiguration()
        if session.canSetSessionPreset(.hd1280x720) { session.sessionPreset = .hd1280x720 }

        if let input { session.removeInput(input); self.input = nil }
        guard let device = device(for: choice) ?? AVCaptureDevice.default(for: .video),
              let newInput = try? AVCaptureDeviceInput(device: device),
              session.canAddInput(newInput) else {
            session.commitConfiguration()
            return
        }
        session.addInput(newInput)
        input = newInput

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
            if session.canAddOutput(output) { session.addOutput(output) }
        }

        if !session.outputs.contains(photoOutput), session.canAddOutput(photoOutput) {
            session.addOutput(photoOutput)
        }
        // Cap stills near what an avatar crop needs; a 48 MP decode just to downscale
        // to 2400 px is a memory spike for no benefit.
        let dims = device.activeFormat.supportedMaxPhotoDimensions
        let capped = dims.filter { max($0.width, $0.height) <= 3000 }
        if let best = capped.max(by: { $0.width * $0.height < $1.width * $1.height })
            ?? dims.min(by: { max($0.width, $0.height) < max($1.width, $1.height) }) {
            photoOutput.maxPhotoDimensions = best
        }
        if let pc = photoOutput.connection(with: .video), pc.isVideoMirroringSupported {
            pc.automaticallyAdjustsVideoMirroring = false
            pc.isVideoMirrored = mirror
        }

        do {
            try device.lockForConfiguration()
            let fps = CMTime(value: 1, timescale: 30)
            let supports30 = device.activeFormat.videoSupportedFrameRateRanges.contains { $0.minFrameRate <= 30 && $0.maxFrameRate >= 30 }
            if supports30 {
                device.activeVideoMinFrameDuration = fps
                device.activeVideoMaxFrameDuration = fps
            }
            device.unlockForConfiguration()
        } catch {}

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
    }

    private func applyRotation(_ auto: CGFloat) {
        let angle = fixedRotation ?? auto
        if let pc = photoOutput.connection(with: .video), pc.isVideoRotationAngleSupported(angle) {
            pc.videoRotationAngle = angle
        }
        guard let conn = output.connection(with: .video), conn.isVideoRotationAngleSupported(angle) else { return }
        conn.videoRotationAngle = angle
    }

    // MARK: Stills (for face portraits, capped near avatar size)

    /// Takes one still, upright and mirrored like the video. Calls back on the session queue.
    func capturePhoto(_ done: @escaping (CGImage?) -> Void) {
        sessionQueue.async {
            guard self.photoHandler == nil, self.session.isRunning, self.session.outputs.contains(self.photoOutput) else {
                done(nil)
                return
            }
            self.photoHandler = done
            self.photoGeneration += 1
            let generation = self.photoGeneration
            // A capture that never answers must not wedge photoBusy for the whole session.
            self.sessionQueue.asyncAfter(deadline: .now() + 5) {
                guard self.photoGeneration == generation, let handler = self.photoHandler else { return }
                self.photoHandler = nil
                handler(nil)
            }
            let settings = AVCapturePhotoSettings()
            settings.maxPhotoDimensions = self.photoOutput.maxPhotoDimensions
            settings.flashMode = .off
            settings.photoQualityPrioritization = .balanced
            self.photoOutput.capturePhoto(with: settings, delegate: self)
        }
    }

    func photoOutput(_ output: AVCapturePhotoOutput, didFinishCaptureFor resolvedSettings: AVCaptureResolvedPhotoSettings, error: Error?) {
        guard error != nil else { return }
        sessionQueue.async {
            self.photoGeneration += 1
            let handler = self.photoHandler
            self.photoHandler = nil
            handler?(nil)
        }
    }

    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        var image: CGImage?
        if error == nil, let data = photo.fileDataRepresentation(), let ui = UIImage(data: data) {
            image = Self.upright(ui, maxSide: 2400)
        }
        sessionQueue.async {
            self.photoGeneration += 1
            let handler = self.photoHandler
            self.photoHandler = nil
            handler?(image)
        }
    }

    /// Applies the photo's orientation (rotation and mirroring) and scales it down to a workable size.
    private static func upright(_ ui: UIImage, maxSide: CGFloat) -> CGImage? {
        let s = ui.size
        let k = min(1, maxSide / max(s.width, s.height))
        let size = CGSize(width: (s.width * k).rounded(), height: (s.height * k).rounded())
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in
            ui.draw(in: CGRect(origin: .zero, size: size))
        }.cgImage
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        let capturedAt = CACurrentMediaTime()
        // Latest-frame-only: if the previous frame hasn't been consumed yet, drop this
        // one before doing any Vision work instead of building a backlog.
        guard acquireFrame() else { return }
        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else {
            releaseFrame()
            return
        }

        var poses: [Pose] = []
        let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer, orientation: .up, options: [:])
        do {
            try handler.perform([poseRequest])
            poses = (poseRequest.results ?? []).compactMap { Pose(observation: $0) }
        } catch {}
        poses.sort { $0.height > $1.height }
        if poses.count > 6 { poses = Array(poses.prefix(6)) }

        let ci = CIImage(cvPixelBuffer: pixelBuffer)
        guard let cg = ciContext.createCGImage(ci, from: ci.extent) else {
            releaseFrame()
            return
        }

        frameCount += 1
        let light: Double? = frameCount % 15 == 0 ? Self.luminance(pixelBuffer) : nil
        if let onFrame {
            onFrame(cg, poses, light, capturedAt) { [weak self] in self?.releaseFrame() }
        } else {
            releaseFrame()
        }
    }

    /// Rough average brightness of a BGRA frame, sampled sparsely.
    private static func luminance(_ pb: CVPixelBuffer) -> Double {
        CVPixelBufferLockBaseAddress(pb, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(pb, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(pb) else { return 1 }
        let w = CVPixelBufferGetWidth(pb), h = CVPixelBufferGetHeight(pb), bpr = CVPixelBufferGetBytesPerRow(pb)
        let ptr = base.assumingMemoryBound(to: UInt8.self)
        var total = 0.0, count = 0.0
        var y = 0
        while y < h {
            var x = 0
            while x < w {
                let o = y * bpr + x * 4
                let b = Double(ptr[o]), g = Double(ptr[o + 1]), r = Double(ptr[o + 2])
                total += 0.299 * r + 0.587 * g + 0.114 * b
                count += 1
                x += 24
            }
            y += 24
        }
        return count > 0 ? total / count / 255.0 : 1
    }
}
