import CoreGraphics
import Foundation
import Vision

/// Only the players, lifted out of the room picture, for the game world (`GameSettings.gameWorld`). The picture
/// is the very frame the mask was made from, so the edge fits even while people move; it runs a moment behind
/// the camera. Draw `image` with `mask` over it (`CutoutImage`) at `area` of the camera picture.
struct PlayerCutout {
    let image: CGImage
    /// White, with the players' shape as its transparency.
    let mask: CGImage
    /// The part of the camera picture it covers (0...1).
    let area: CGRect
    /// Outlines made from the same frame. The live skeletons and outlines are a little ahead of this picture.
    let outlines: [Int: BodyOutline]
}

/// Makes the players' outlines off the main thread, one picture at a time: a picture that comes in while the
/// last one is still being worked on is skipped, so outlines never queue up behind the game.
final class OutlineMaker {
    private let queue = DispatchQueue(label: "jomsnap.outline", qos: .userInitiated)
    /// Main thread only.
    private(set) var busy = false

    /// `useCamera` off builds the lines from the skeletons alone, which costs next to nothing (a hot phone).
    func make(image: CGImage, players: [Int: Pose], others: [Pose], useCamera: Bool, cutout: Bool = false,
              done: @escaping ([Int: BodyOutline], PlayerCutout?) -> Void) {
        guard !busy, !players.isEmpty else { return }
        busy = true
        queue.async {
            let (shapes, cut) = Self.work(image: image, players: players, others: others, useCamera: useCamera, sharp: false, cutout: cutout)
            DispatchQueue.main.async {
                self.busy = false
                done(shapes.mapValues(\.outline), cut)
            }
        }
    }

    /// `sharp` takes the time for the best mask: the snapshot, which is judged and saved.
    static func work(image: CGImage, players: [Int: Pose], others: [Pose], useCamera: Bool, sharp: Bool, cutout: Bool)
        -> (shapes: [Int: OutlineMath.Shape], cutout: PlayerCutout?) {
        let aspect = CGFloat(image.width) / CGFloat(max(1, image.height))
        // Only the part with the players in it: Vision shrinks the whole picture to its own small size, so
        // cutting away the empty room (and the crowd at the sides) keeps people bigger and the line better.
        let area = OutlineMath.area(Array(players.values), aspect: aspect)
        let mask = useCamera ? personMask(image, area: area, sharp: sharp) : nil
        let shapes = OutlineMath.shapes(players: players, others: others, mask: mask, aspect: aspect, detail: sharp ? 150 : 100)
        guard cutout, !area.isNull, area.width > 0, area.height > 0 else { return (shapes, nil) }
        return (shapes, cut(image, players: players, others: others, mask: mask, area: mask?.area ?? area, aspect: aspect,
                            size: sharp ? 960 : 480, outlines: shapes.mapValues(\.outline)))
    }

    private static func cut(_ image: CGImage, players: [Int: Pose], others: [Pose], mask: PersonMask?, area: CGRect,
                            aspect: CGFloat, size: Int, outlines: [Int: BodyOutline]) -> PlayerCutout? {
        let W = CGFloat(image.width), H = CGFloat(image.height)
        let rect = CGRect(x: area.minX * W, y: area.minY * H, width: area.width * W, height: area.height * H).integral
            .intersection(CGRect(x: 0, y: 0, width: W, height: H))
        guard rect.width >= 32, rect.height >= 32, let part = image.cropping(to: rect) else { return nil }
        // The whole pixels that were cut, so picture and mask line up exactly.
        let real = CGRect(x: rect.minX / W, y: rect.minY / H, width: rect.width / W, height: rect.height / H)
        let made = OutlineMath.cutout(players: players, others: others, mask: mask, area: real, aspect: aspect, size: size)
        guard made.width > 0, let ctx = CGContext(data: nil, width: made.width, height: made.height, bitsPerComponent: 8,
                                                  bytesPerRow: made.width * 4, space: CGColorSpaceCreateDeviceRGB(),
                                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
              let data = ctx.data else { return nil }
        let px = data.assumingMemoryBound(to: UInt8.self)
        for (i, a) in made.alpha.enumerated() {
            for k in 0..<4 { px[i * 4 + k] = a }
        }
        guard let shape = ctx.makeImage() else { return nil }
        return PlayerCutout(image: part, mask: shape, area: real, outlines: outlines)
    }

    private static func personMask(_ image: CGImage, area: CGRect, sharp: Bool) -> PersonMask? {
        #if targetEnvironment(simulator)
        // The simulator has no person segmentation, so its outlines always come from the skeletons.
        return nil
        #else
        guard !area.isNull else { return nil }
        let W = CGFloat(image.width), H = CGFloat(image.height)
        let crop = CGRect(x: area.minX * W, y: area.minY * H, width: area.width * W, height: area.height * H).integral
            .intersection(CGRect(x: 0, y: 0, width: W, height: H))
        guard crop.width >= 32, crop.height >= 32, let part = image.cropping(to: crop) else { return nil }
        // A new request each time: it smooths over a video, and the cut-out moves with the players.
        let request = VNGeneratePersonSegmentationRequest()
        request.qualityLevel = sharp ? .accurate : .balanced
        request.outputPixelFormat = kCVPixelFormatType_OneComponent8
        do { try VNImageRequestHandler(cgImage: part, orientation: .up, options: [:]).perform([request]) } catch { return nil }
        guard let buffer = request.results?.first?.pixelBuffer else { return nil }
        CVPixelBufferLockBaseAddress(buffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(buffer) else { return nil }
        let w = CVPixelBufferGetWidth(buffer), h = CVPixelBufferGetHeight(buffer), bpr = CVPixelBufferGetBytesPerRow(buffer)
        guard w > 0, h > 0 else { return nil }
        var values = [UInt8](repeating: 0, count: w * h)
        values.withUnsafeMutableBytes { out in
            guard let to = out.baseAddress else { return }
            for y in 0..<h { memcpy(to + y * w, base + y * bpr, w) }
        }
        return PersonMask(width: w, height: h, values: values,
                          area: CGRect(x: crop.minX / W, y: crop.minY / H, width: crop.width / W, height: crop.height / H))
        #endif
    }
}
