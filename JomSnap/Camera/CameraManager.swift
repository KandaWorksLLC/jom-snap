import AVFoundation
import CoreImage
import ImageIO
import Vision
import UIKit

/// Runs the camera at 1920x1080 / 30 fps, tracks bodies on every frame and hands
/// back an upright, mirrored (for the front camera) image with poses in the same coordinates.
final class CameraManager: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, AVCapturePhotoCaptureDelegate {
    let session = AVCaptureSession()
    private let output = AVCaptureVideoDataOutput()
    private let photoOutput = AVCapturePhotoOutput()
    private var photoHandler: ((CGImage?) -> Void)?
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
    private let poseRequest = VNDetectHumanBodyPoseRequest()
    private var frameCount = 0

    /// Called on the video queue: frame image, poses, and a light level (0...1) every 15 frames.
    var onFrame: ((CGImage, [Pose], Double?) -> Void)?
    /// The camera's own heat and power pressure (serious or worse means it may soon slow down or stop).
    var onPressure: ((AVCaptureDevice.SystemPressureState.Level) -> Void)?
    private var pressureObservation: NSKeyValueObservation?
    /// 30, or 24 while the phone is hot.
    private var targetFPS: Int32 = 30

    /// -1 = follow the device; otherwise a fixed rotation in degrees.
    private var fixedRotation: CGFloat?
    /// The rotation last applied, so the log only notes real changes.
    private var appliedAngle: CGFloat = -1

    func start(_ choice: CameraChoice, mirror: Bool, rotation: Int) {
        Diagnostics.log("Camera on: \(choice.rawValue), mirror \(mirror), rotation \(rotation < 0 ? "auto" : "\(rotation)")")
        sessionQueue.async {
            self.fixedRotation = rotation >= 0 ? CGFloat(rotation) : nil
            self.configure(choice: choice, mirror: mirror)
            if !self.session.isRunning { self.session.startRunning() }
        }
    }

    func stop() {
        Diagnostics.log("Camera off")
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
        // No session preset: the 1080p activeFormat chosen below decides the size (setting it moves the session
        // to .inputPriority anyway).

        if let input { session.removeInput(input); self.input = nil }
        guard let device = device(for: choice) ?? AVCaptureDevice.default(for: .video),
              let newInput = try? AVCaptureDeviceInput(device: device),
              session.canAddInput(newInput) else {
            session.commitConfiguration()
            Diagnostics.log("Camera could not be opened")
            return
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
            if session.canAddOutput(output) { session.addOutput(output) }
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
            self.photoOutput.capturePhoto(with: settings, delegate: self)
        }
    }

    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        let data = error == nil ? photo.fileDataRepresentation() : nil
        sessionQueue.async {
            let handler = self.photoHandler
            let maxSide = self.photoMaxSide
            self.photoHandler = nil
            DispatchQueue.global(qos: .userInitiated).async {
                handler?(data.flatMap { Self.decodeUpright($0, maxSide: maxSide) })
            }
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

        var poses: [Pose] = []
        let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer, orientation: .up, options: [:])
        do {
            try handler.perform([poseRequest])
            poses = (poseRequest.results ?? []).compactMap { Pose(observation: $0) }
        } catch {}
        poses.sort { $0.height > $1.height }
        // Everyone counts: this used to keep only the 6 tallest, so grown-ups watching pushed small kids out of
        // their own game. The limit is only there for a packed hall.
        if poses.count > 20 { poses = Array(poses.prefix(20)) }
        readClothes(&poses, from: pixelBuffer)

        let ci = CIImage(cvPixelBuffer: pixelBuffer)
        guard let cg = ciContext.createCGImage(ci, from: ci.extent) else { return }

        frameCount += 1
        let light: Double? = frameCount % 15 == 0 ? Self.luminance(pixelBuffer) : nil
        onFrame?(cg, poses, light)
    }

    /// Adds what each person wears, read straight from the frame (a couple of hundred pixels per person).
    private func readClothes(_ poses: inout [Pose], from pb: CVPixelBuffer) {
        guard !poses.isEmpty else { return }
        CVPixelBufferLockBaseAddress(pb, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(pb, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(pb) else { return }
        let w = CVPixelBufferGetWidth(pb), h = CVPixelBufferGetHeight(pb), bpr = CVPixelBufferGetBytesPerRow(pb)
        guard w > 0, h > 0 else { return }
        let ptr = base.assumingMemoryBound(to: UInt8.self)
        let aspect = CGFloat(w) / CGFloat(h)
        for i in poses.indices {
            poses[i].clothes = ClothesPrint(pose: poses[i], aspect: aspect) { p in
                let x = min(w - 1, max(0, Int(p.x * CGFloat(w)))), y = min(h - 1, max(0, Int(p.y * CGFloat(h))))
                let at = y * bpr + x * 4
                return (r: Float(ptr[at + 2]) / 255, g: Float(ptr[at + 1]) / 255, b: Float(ptr[at]) / 255)
            }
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
