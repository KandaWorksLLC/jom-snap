import CoreImage
import CoreImage.CIFilterBuiltins
import Vision
import UIKit

/// Heavier Vision work that only runs at specific moments (snapshot, onboarding).
enum VisionJobs {
    private static let ciContext = CIContext(options: [.cacheIntermediates: false])

    /// One Vision pass over a frame. At a snapshot the identity check, Funny Faces and the person outlines
    /// share its handler and its face landmarks, instead of each building a handler and finding the same
    /// faces again.
    final class FramePass {
        let image: CGImage
        let handler: VNImageRequestHandler
        /// Every face in the frame, with landmarks. Found on first use, once.
        lazy var faces: [VNFaceObservation] = {
            let request = VNDetectFaceLandmarksRequest()
            do { try self.handler.perform([request]) } catch { return [] }
            return request.results ?? []
        }()

        init(_ image: CGImage) {
            self.image = image
            handler = VNImageRequestHandler(cgImage: image, orientation: .up, options: [:])
        }
    }

    /// Sampled outline points (normalized, top-left origin) for each player, from person instance masks.
    static func personOutlines(image: CGImage, poses: [Int: Pose]) -> [Int: [CGPoint]] {
        personOutlines(pass: FramePass(image), poses: poses)
    }

    static func personOutlines(pass: FramePass, poses: [Int: Pose]) -> [Int: [CGPoint]] {
        guard !poses.isEmpty else { return [:] }
        let request = VNGeneratePersonInstanceMaskRequest()
        do { try pass.handler.perform([request]) } catch { return [:] }
        guard let observation = request.results?.first else { return [:] }

        let buffer = observation.instanceMask
        CVPixelBufferLockBaseAddress(buffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(buffer) else { return [:] }
        let w = CVPixelBufferGetWidth(buffer), h = CVPixelBufferGetHeight(buffer)
        let bpr = CVPixelBufferGetBytesPerRow(buffer)
        guard w > 0, h > 0 else { return [:] }
        let ptr = base.assumingMemoryBound(to: UInt8.self)

        var byLabel: [UInt8: [CGPoint]] = [:]
        let step = max(1, w / 160)
        var y = 0
        while y < h {
            var x = 0
            while x < w {
                let v = ptr[y * bpr + x]
                if v != 0 {
                    byLabel[v, default: []].append(CGPoint(x: (CGFloat(x) + 0.5) / CGFloat(w), y: (CGFloat(y) + 0.5) / CGFloat(h)))
                }
                x += step
            }
            y += step
        }

        func label(at p: CGPoint) -> UInt8 {
            let x = min(w - 1, max(0, Int(p.x * CGFloat(w))))
            let y = min(h - 1, max(0, Int(p.y * CGFloat(h))))
            return ptr[y * bpr + x]
        }

        // Each player claims the person instance most of their torso joints sit on.
        var claims: [UInt8: [Int]] = [:]
        let anchors: [Joint] = [.neck, .root, .leftShoulder, .rightShoulder, .leftHip, .rightHip, .nose]
        for (pid, pose) in poses {
            var votes: [UInt8: Int] = [:]
            for j in anchors {
                if let p = pose[j] {
                    let l = label(at: p)
                    if l != 0 { votes[l, default: 0] += 1 }
                }
            }
            if votes.isEmpty {
                // No torso joint landed on a person (a coarse mask, or someone lying down): let every joint vote.
                for p in pose.points.values {
                    let l = label(at: p)
                    if l != 0 { votes[l, default: 0] += 1 }
                }
            }
            if let best = votes.max(by: { $0.value < $1.value })?.key { claims[best, default: []].append(pid) }
        }

        // Vision gives people who touch or overlap (feet together, one leaning on another) one shared outline,
        // so a star touched by one player used to score for both. Hand each outline point to the player whose
        // skeleton is nearest, and drop points far from every skeleton (someone who isn't playing).
        let aspect = CGFloat(pass.image.width) / CGFloat(max(1, pass.image.height))
        var result: [Int: [CGPoint]] = [:]
        for (instance, pids) in claims {
            let owners: [(pid: Int, bones: [Segment], reach: CGFloat)] = pids.compactMap { pid in
                guard let pose = poses[pid] else { return nil }
                let span = max(pose.height, hypot(pose.bounds.width * aspect, pose.bounds.height))
                return (pid, segments(pose, aspect: aspect), max(0.06, span * 0.3))
            }
            for o in owners { result[o.pid] = [] }
            for p in byLabel[instance] ?? [] {
                let q = CGPoint(x: p.x * aspect, y: p.y)
                var best = -1, nearest = CGFloat.infinity
                for (i, o) in owners.enumerated() {
                    let d = distance(q, o.bones)
                    if d < nearest { nearest = d; best = i }
                }
                if best >= 0, nearest <= owners[best].reach { result[owners[best].pid, default: []].append(p) }
            }
        }
        return result
    }

    private typealias Segment = (a: CGPoint, b: CGPoint)

    /// The pose's bones (and every joint, for joints without a partner), with x scaled by the image's aspect
    /// so distances come out in image-height units.
    private static func segments(_ pose: Pose, aspect: CGFloat) -> [Segment] {
        func s(_ p: CGPoint) -> CGPoint { CGPoint(x: p.x * aspect, y: p.y) }
        var out: [Segment] = []
        for (a, b) in Joint.bones {
            if let pa = pose[a], let pb = pose[b] { out.append((s(pa), s(pb))) }
        }
        for q in pose.points.values { out.append((s(q), s(q))) }
        return out
    }

    private static func distance(_ p: CGPoint, _ bones: [Segment]) -> CGFloat {
        var best = CGFloat.infinity
        for (a, b) in bones {
            let dx = b.x - a.x, dy = b.y - a.y
            let len2 = dx * dx + dy * dy
            let t = len2 > 0 ? min(1, max(0, ((p.x - a.x) * dx + (p.y - a.y) * dy) / len2)) : 0
            best = min(best, hypot(p.x - (a.x + t * dx), p.y - (a.y + t * dy)))
        }
        return best
    }

    struct FaceFind {
        let playerID: Int
        let quality: Float
        /// Nil when this face wouldn't beat the player's current picture, so the portrait filter was skipped.
        let avatar: CGImage?
        /// Face signature from the face-recognition model, for matching saved profiles (nil if no model).
        var signature: [Float]?
    }

    /// Finds faces, matches them to players by nose position, scores sharpness, and makes portraits.
    /// `beat`: per player, the quality a face must beat to replace their current picture. Faces that can't
    /// skip the portrait filter (it ran for every face on every scan before).
    static func captureFaces(image: CGImage, poses: [Int: Pose], beat: [Int: Float] = [:]) -> [FaceFind] {
        guard !poses.isEmpty else { return [] }
        let handler = VNImageRequestHandler(cgImage: image, orientation: .up, options: [:])
        let rects = VNDetectFaceRectanglesRequest()
        do { try handler.perform([rects]) } catch { return [] }
        guard let faces = rects.results, !faces.isEmpty else { return [] }

        let quality = VNDetectFaceCaptureQualityRequest()
        quality.inputFaceObservations = faces
        try? handler.perform([quality])
        let scored = withLandmarks(quality.results ?? faces, handler: handler)

        var finds: [FaceFind] = []
        var used = Set<Int>()
        let W = CGFloat(image.width), H = CGFloat(image.height)
        for item in scored {
            let face = item.face
            let bb = face.boundingBox
            let rect = CGRect(x: bb.minX, y: 1 - bb.maxY, width: bb.width, height: bb.height)
            let grown = rect.insetBy(dx: -rect.width * 0.4, dy: -rect.height * 0.4)
            guard let pid = poses.first(where: { !used.contains($0.key) && ($0.value.head.map { grown.contains($0) } ?? false) })?.key else { continue }
            used.insert(pid)

            let side = max(rect.width * W, rect.height * H) * 1.6
            let cx = rect.midX * W, cy = rect.midY * H
            var crop = CGRect(x: cx - side / 2, y: cy - side / 2, width: side, height: side)
            crop = crop.intersection(CGRect(x: 0, y: 0, width: W, height: H)).integral
            guard crop.width > 8, crop.height > 8, let cropped = image.cropping(to: crop) else { continue }
            let q = item.quality ?? 0.1
            var avatar: CGImage?
            if q > (beat[pid] ?? -.infinity) {
                let small = capped(cropped)
                avatar = portrait(small) ?? small
            }
            let sig = FaceRecognizer.shared.signature(image: image, face: face)
            finds.append(FaceFind(playerID: pid, quality: q, avatar: avatar, signature: sig))
        }
        return finds
    }

    // MARK: Face recognition for profiles

    /// Adds eye landmarks to faces (used to straighten tilted faces before recognition),
    /// keeping each face's capture-quality score from the input.
    static func withLandmarks(_ faces: [VNFaceObservation], handler: VNImageRequestHandler) -> [(face: VNFaceObservation, quality: Float?)] {
        let lm = VNDetectFaceLandmarksRequest()
        lm.inputFaceObservations = faces
        try? handler.perform([lm])
        let out = lm.results ?? []
        var pairs: [(face: VNFaceObservation, quality: Float?)] = []
        for (i, f) in faces.enumerated() {
            let withMarks: VNFaceObservation = (out.count == faces.count) ? out[i] : f
            pairs.append((face: withMarks, quality: f.faceCaptureQuality))
        }
        return pairs
    }

    /// Face signatures for each player in a frame (by head position), for checking who is who at the snapshot.
    static func faceSignatures(image: CGImage, poses: [Int: Pose]) -> [Int: [Float]] {
        faceSignatures(pass: FramePass(image), poses: poses)
    }

    static func faceSignatures(pass: FramePass, poses: [Int: Pose]) -> [Int: [Float]] {
        guard FaceRecognizer.shared.isAvailable, !poses.isEmpty else { return [:] }
        let image = pass.image
        let faces = pass.faces
        guard !faces.isEmpty else { return [:] }
        var out: [Int: [Float]] = [:]
        var used = Set<Int>()
        for (pid, pose) in poses.sorted(by: { $0.key < $1.key }) {
            guard let head = pose.head else { continue }
            var bestIndex: Int?
            var bestDist = CGFloat.greatestFiniteMagnitude
            for (i, f) in faces.enumerated() where !used.contains(i) {
                let d = hypot(f.boundingBox.midX - head.x, (1 - f.boundingBox.midY) - head.y)
                if d < bestDist { bestDist = d; bestIndex = i }
            }
            guard let bestIndex else { continue }
            let face = faces[bestIndex]
            let bb = face.boundingBox
            let rect = CGRect(x: bb.minX, y: 1 - bb.maxY, width: bb.width, height: bb.height)
            // The face must actually be this player's head, and big enough to recognize.
            guard rect.insetBy(dx: -rect.width * 0.5, dy: -rect.height * 0.5).contains(head),
                  bb.width * CGFloat(image.width) >= 40 else { continue }
            used.insert(bestIndex)
            if let sig = FaceRecognizer.shared.signature(image: image, face: face) { out[pid] = sig }
        }
        return out
    }

    /// Faces at least `minSize` across (as a share of the picture's width or height), in top-left-origin
    /// picture units. A cheap check, used to spot someone too close for the body tracker.
    static func bigFaces(image: CGImage, minSize: CGFloat) -> [CGRect] {
        let handler = VNImageRequestHandler(cgImage: image, orientation: .up, options: [:])
        let request = VNDetectFaceRectanglesRequest()
        do { try handler.perform([request]) } catch { return [] }
        var out: [CGRect] = []
        for f in request.results ?? [] {
            let bb = f.boundingBox
            if max(bb.width, bb.height) >= minSize {
                out.append(CGRect(x: bb.minX, y: 1 - bb.maxY, width: bb.width, height: bb.height))
            }
        }
        return out
    }

    struct ProfileShot {
        let photo: CGImage
        let signature: [Float]
        let quality: Float
    }

    /// For creating a profile: finds the biggest, clearest face in a photo and returns a portrait and its signature.
    static func profileShot(image: CGImage) -> ProfileShot? {
        let handler = VNImageRequestHandler(cgImage: image, orientation: .up, options: [:])
        let rects = VNDetectFaceRectanglesRequest()
        do { try handler.perform([rects]) } catch { return nil }
        guard let faces = rects.results, !faces.isEmpty else { return nil }
        let quality = VNDetectFaceCaptureQualityRequest()
        quality.inputFaceObservations = faces
        try? handler.perform([quality])
        let scored = withLandmarks(quality.results ?? faces, handler: handler)
        guard let item = scored.max(by: { $0.face.boundingBox.width < $1.face.boundingBox.width }) else { return nil }
        let face = item.face
        let bb = face.boundingBox
        let rect = CGRect(x: bb.minX, y: 1 - bb.maxY, width: bb.width, height: bb.height)
        let W = CGFloat(image.width), H = CGFloat(image.height)
        let side = max(rect.width * W, rect.height * H) * 1.7
        var crop = CGRect(x: rect.midX * W - side / 2, y: rect.midY * H - side / 2, width: side, height: side)
        crop = crop.intersection(CGRect(x: 0, y: 0, width: W, height: H)).integral
        guard let cropped = image.cropping(to: crop), let sig = FaceRecognizer.shared.signature(image: image, face: face) else { return nil }
        let photo = capped(cropped)
        return ProfileShot(photo: portrait(photo) ?? photo, signature: sig, quality: item.quality ?? 0.3)
    }

    /// Scales an image down so its longer side is at most `maxSide` pixels (never up). Face crops keep their
    /// native pixels up to this size: sharp on a 4K TV, without storing huge photos.
    static func capped(_ image: CGImage, maxSide: Int = 1024) -> CGImage {
        let long = max(image.width, image.height)
        guard long > maxSide else { return image }
        let k = CGFloat(maxSide) / CGFloat(long)
        let w = max(1, Int((CGFloat(image.width) * k).rounded()))
        let h = max(1, Int((CGFloat(image.height) * k).rounded()))
        let space = image.colorSpace.flatMap { $0.model == .rgb ? $0 : nil } ?? CGColorSpace(name: CGColorSpace.sRGB)!
        guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return image }
        ctx.interpolationQuality = .high
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        return ctx.makeImage() ?? image
    }

    /// One player's face at the snapshot: how open the mouth and each eye are, and the head angles.
    struct FaceReading {
        let center: CGPoint      // normalized, top-left origin
        let mouthOpen: CGFloat   // inner-lip gap / face height
        let eyeA: CGFloat        // eye opening (height / width) for each eye
        let eyeB: CGFloat
        let roll: CGFloat        // radians, head tilt
        let yaw: CGFloat         // radians, looking sideways
    }

    /// Reads face landmarks for each player, matched by head position.
    static func readFaces(image: CGImage, poses: [Int: Pose]) -> [Int: FaceReading] {
        readFaces(pass: FramePass(image), poses: poses)
    }

    static func readFaces(pass: FramePass, poses: [Int: Pose]) -> [Int: FaceReading] {
        let faces = pass.faces
        guard !faces.isEmpty else { return [:] }

        func span(_ region: VNFaceLandmarkRegion2D?) -> CGSize? {
            guard let pts = region?.normalizedPoints, pts.count >= 3 else { return nil }
            let xs = pts.map { CGFloat($0.x) }, ys = pts.map { CGFloat($0.y) }
            return CGSize(width: (xs.max() ?? 0) - (xs.min() ?? 0), height: (ys.max() ?? 0) - (ys.min() ?? 0))
        }
        func openness(_ region: VNFaceLandmarkRegion2D?) -> CGFloat {
            guard let s = span(region), s.width > 0.001 else { return 0.3 }
            return s.height / s.width
        }

        var readings: [(CGPoint, FaceReading)] = []
        for face in faces {
            let bb = face.boundingBox
            let center = CGPoint(x: bb.midX, y: 1 - bb.midY)
            let lm = face.landmarks
            let mouth = span(lm?.innerLips)?.height ?? 0
            readings.append((center, FaceReading(
                center: center,
                mouthOpen: mouth,
                eyeA: openness(lm?.leftEye),
                eyeB: openness(lm?.rightEye),
                roll: CGFloat(face.roll?.doubleValue ?? 0),
                yaw: CGFloat(face.yaw?.doubleValue ?? 0))))
        }

        var out: [Int: FaceReading] = [:]
        var used = Set<Int>()
        // With no poses (very close to the camera), hand faces out left to right.
        if poses.isEmpty { return [:] }
        for (pid, pose) in poses.sorted(by: { $0.key < $1.key }) {
            let anchor = pose.head ?? pose[.nose] ?? pose.center
            let best = readings.enumerated()
                .filter { !used.contains($0.offset) }
                .min { hypot($0.element.0.x - anchor.x, $0.element.0.y - anchor.y) < hypot($1.element.0.x - anchor.x, $1.element.0.y - anchor.y) }
            guard let best, hypot(best.element.0.x - anchor.x, best.element.0.y - anchor.y) < 0.25 else { continue }
            used.insert(best.offset)
            out[pid] = best.element.1
        }
        return out
    }

    /// Natural colors with light smoothing, for a clean sticker-style portrait.
    static func portrait(_ image: CGImage) -> CGImage? {
        let input = CIImage(cgImage: image)
        let smooth = CIFilter.noiseReduction()
        smooth.inputImage = input
        smooth.noiseLevel = 0.02
        smooth.sharpness = 0.5
        let color = CIFilter.colorControls()
        color.inputImage = smooth.outputImage ?? input
        color.saturation = 1.08
        color.contrast = 1.03
        guard let out = color.outputImage else { return nil }
        return ciContext.createCGImage(out, from: input.extent)
    }

    /// Posterized colors plus ink lines for a cartoon-style look.
    static func cartoon(_ image: CGImage) -> CGImage? {
        let input = CIImage(cgImage: image)
        let color = CIFilter.colorControls()
        color.inputImage = input
        color.saturation = 1.45
        color.contrast = 1.12
        color.brightness = 0.03
        let poster = CIFilter.colorPosterize()
        poster.inputImage = color.outputImage
        poster.levels = 6
        guard let base = poster.outputImage else { return nil }
        let lines = CIFilter.lineOverlay()
        lines.inputImage = input
        lines.edgeIntensity = 1.2
        lines.threshold = 0.15
        let out = lines.outputImage?.composited(over: base) ?? base
        return ciContext.createCGImage(out, from: input.extent)
    }
}
