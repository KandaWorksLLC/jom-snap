import CoreImage
// Named FaceRecognizer (not FaceEmbedder) because Xcode generates a Swift class named after the model file.
import CoreML
import Vision

/// On-device face recognition. Runs the bundled FaceEmbedder model (FaceNet, converted to Core ML by
/// `tools/convert_face_model.py`) on a straightened face crop and returns a 512-number signature.
/// Two signatures of the same person point the same way: compare them with `similarity` (cosine).
/// Same person is usually 0.6 to 0.9, different people under about 0.35.
final class FaceRecognizer {
    static let shared = FaceRecognizer()

    private let ciContext = CIContext(options: [.cacheIntermediates: false])
    private let lock = NSLock()
    private var loaded = false
    private var model: VNCoreMLModel?

    /// False when the model is missing from the app bundle (recognition is then switched off).
    var isAvailable: Bool { loadIfNeeded() != nil }

    private func loadIfNeeded() -> VNCoreMLModel? {
        lock.lock(); defer { lock.unlock() }
        if loaded { return model }
        loaded = true
        guard let url = Bundle.main.url(forResource: "FaceEmbedder", withExtension: "mlmodelc") else { return nil }
        let config = MLModelConfiguration()
        config.computeUnits = .all
        if let ml = try? MLModel(contentsOf: url, configuration: config) {
            model = try? VNCoreMLModel(for: ml)
        }
        return model
    }

    /// The signature for one face in an image, or nil if the face is too small or the model is missing.
    /// `face` should have landmarks when possible, so tilted heads are straightened first.
    func signature(image: CGImage, face: VNFaceObservation) -> [Float]? {
        guard let model = loadIfNeeded(), let crop = alignedCrop(image: image, face: face) else { return nil }
        let request = VNCoreMLRequest(model: model)
        request.imageCropAndScaleOption = .scaleFill
        let handler = VNImageRequestHandler(cgImage: crop, orientation: .up, options: [:])
        do { try handler.perform([request]) } catch { return nil }
        guard let obs = request.results?.first as? VNCoreMLFeatureValueObservation,
              let array = obs.featureValue.multiArrayValue else { return nil }
        let n = array.count
        guard n >= 64 else { return nil }
        var out = [Float](repeating: 0, count: n)
        for i in 0..<n { out[i] = array[i].floatValue }
        return Self.normalized(out)
    }

    /// Cosine similarity between two signatures (1 = identical, around 0 = unrelated).
    static func similarity(_ a: [Float], _ b: [Float]) -> Float {
        guard a.count == b.count, !a.isEmpty else { return 0 }
        var dot: Float = 0, na: Float = 0, nb: Float = 0
        for i in 0..<a.count {
            dot += a[i] * b[i]
            na += a[i] * a[i]
            nb += b[i] * b[i]
        }
        let d = (na * nb).squareRoot()
        return d > 0 ? dot / d : 0
    }

    static func normalized(_ v: [Float]) -> [Float] {
        var sum: Float = 0
        for x in v { sum += x * x }
        let n = sum.squareRoot()
        return n > 0 ? v.map { $0 / n } : v
    }

    /// Rotates the image so the eyes are level, then crops a square around the face.
    /// FaceNet was trained on tight, upright crops, so this makes a big difference for tilted heads.
    private func alignedCrop(image: CGImage, face: VNFaceObservation) -> CGImage? {
        let W = CGFloat(image.width), H = CGFloat(image.height)
        let bb = face.boundingBox  // normalized, bottom-left origin (same as Core Image)
        let faceRect = CGRect(x: bb.minX * W, y: bb.minY * H, width: bb.width * W, height: bb.height * H)
        guard faceRect.width >= 32 else { return nil }
        var center = CGPoint(x: faceRect.midX, y: faceRect.midY)
        var angle: CGFloat = 0

        let size = CGSize(width: W, height: H)
        if let le = face.landmarks?.leftEye?.pointsInImage(imageSize: size),
           let re = face.landmarks?.rightEye?.pointsInImage(imageSize: size),
           !le.isEmpty, !re.isEmpty {
            let l = Self.mean(le), r = Self.mean(re)
            // Vision's "left eye" is the person's left, which is on the right of the image.
            let a = l.x < r.x ? l : r, b = l.x < r.x ? r : l
            angle = atan2(b.y - a.y, b.x - a.x)
            // Shift the center a little toward the eyes, as in the training crops.
            let eyeMid = CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2)
            center = CGPoint(x: (center.x * 2 + eyeMid.x) / 3, y: (center.y * 2 + eyeMid.y) / 3)
        } else if let roll = face.roll?.doubleValue {
            angle = -CGFloat(roll)
        }

        let side = max(faceRect.width, faceRect.height) * 1.3
        let rotate = CGAffineTransform(translationX: center.x, y: center.y)
            .rotated(by: -angle)
            .translatedBy(x: -center.x, y: -center.y)
        let rotated = CIImage(cgImage: image).transformed(by: rotate)
        let crop = CGRect(x: center.x - side / 2, y: center.y - side / 2, width: side, height: side)
        let cropped = rotated.cropped(to: crop)
        guard !cropped.extent.isEmpty else { return nil }
        // Scale down here so the model input step is cheap.
        let scale = 160 / side
        let small = cropped
            .transformed(by: CGAffineTransform(translationX: -crop.minX, y: -crop.minY))
            .transformed(by: CGAffineTransform(scaleX: scale, y: scale))
        return ciContext.createCGImage(small, from: CGRect(x: 0, y: 0, width: 160, height: 160))
    }

    private static func mean(_ pts: [CGPoint]) -> CGPoint {
        var x: CGFloat = 0, y: CGFloat = 0
        for p in pts { x += p.x; y += p.y }
        return CGPoint(x: x / CGFloat(pts.count), y: y / CGFloat(pts.count))
    }
}

/// Decides when body tracking has swapped two people, from the faces seen in one frame.
enum IdentityCheck {
    /// How much better the best person must score than the runner-up before we act.
    static let margin: Float = 0.15

    /// Pairs of player slots whose people should be swapped back.
    /// `faces`: the face signature found at each slot's head. `refs`: each slot's known face signatures.
    /// A swap needs one face to clearly belong to the other slot, and the other slot's face to either point
    /// back or be unclear. Faces that clearly match their own slot are never moved.
    static func swaps(faces: [Int: [Float]], refs: [Int: [[Float]]]) -> [(Int, Int)] {
        func score(_ sig: [Float], _ slot: Int) -> Float {
            var best: Float = -1
            for r in refs[slot] ?? [] { best = max(best, FaceRecognizer.similarity(sig, r)) }
            return best
        }
        var claim: [Int: Int] = [:]
        for (slot, sig) in faces {
            let ranked = refs.keys.map { (slot: $0, sim: score(sig, $0)) }.sorted { $0.sim > $1.sim }
            guard let top = ranked.first, top.sim >= ProfileStore.sureThreshold else { continue }
            let second: Float = ranked.count > 1 ? ranked[1].sim : -1
            guard top.sim - second >= margin else { continue }
            claim[slot] = top.slot
        }
        var done = Set<Int>()
        for (slot, who) in claim where slot == who { done.insert(slot) }
        var out: [(Int, Int)] = []
        for slot in claim.keys.sorted() {
            guard let who = claim[slot], who != slot, !done.contains(slot), !done.contains(who) else { continue }
            if let back = claim[who], back != slot { continue }
            out.append((slot, who))
            done.insert(slot)
            done.insert(who)
        }
        return out
    }

    /// A clear face less like its player than this is somebody else (different people score under 0.35, and a
    /// small or blurry face of the right person can dip, so the bar is well below that).
    static let stranger: Float = 0.2

    /// Slots whose face is surely their own player, and slots whose face belongs to nobody we know there.
    static func verdicts(faces: [Int: [Float]], refs: [Int: [[Float]]]) -> (own: Set<Int>, strange: Set<Int>) {
        var own = Set<Int>(), strange = Set<Int>()
        for (slot, sig) in faces {
            guard let mine = refs[slot], !mine.isEmpty else { continue }
            let best = mine.map { FaceRecognizer.similarity(sig, $0) }.max() ?? -1
            if best >= ProfileStore.sureThreshold { own.insert(slot) }
            if best < stranger { strange.insert(slot) }
        }
        return (own, strange)
    }
}

/// Finds missing players again by face. A player the body tracker has lost comes back when their face is seen
/// on a body nobody is following, or their clothes are (`Tracker.refindByClothes`): never by guessing from
/// position, so no stranger ever plays (Kelvin: no unknown players).
enum RefindCheck {
    /// A single look this sure is enough. Below it, two looks in a row must agree (see `GameEngine.refind`).
    static var sure: Float { ProfileStore.sureThreshold }
    /// The least a face must match a missing player to count as a look at all.
    static let least: Float = 0.5
    /// How far ahead of every other player the missing player must be, so a face that could be someone
    /// already playing (Vision sometimes sees one person as two bodies) never counts.
    static let margin: Float = 0.12
    /// With clothes this alike, a face only half recognized (small, far back) is enough.
    static let dressed: Float = 0.75
    static let leastDressed: Float = 0.35

    /// Body → (missing player, similarity). `faces`: the face signature found on each unfollowed body.
    /// `refs`: every locked player's face signatures (profile plus this session). `missing`: who to look for.
    /// `clothes`: how alike each body's clothes are to each missing player's.
    static func looks(faces: [Int: [Float]], refs: [Int: [[Float]]], missing: Set<Int>, clothes: [Int: [Int: Float]] = [:]) -> [Int: (player: Int, sim: Float)] {
        func score(_ sig: [Float], _ slot: Int) -> Float {
            var best: Float = -1
            for r in refs[slot] ?? [] { best = max(best, FaceRecognizer.similarity(sig, r)) }
            return best
        }
        var pairs: [(sim: Float, body: Int, player: Int)] = []
        for (body, sig) in faces {
            let ranked = refs.keys.map { (slot: $0, sim: score(sig, $0)) }.sorted { $0.sim > $1.sim }
            guard let top = ranked.first, missing.contains(top.slot),
                  top.sim >= ((clothes[body]?[top.slot] ?? 0) >= dressed ? leastDressed : least) else { continue }
            let second: Float = ranked.count > 1 ? ranked[1].sim : -1
            guard top.sim - second >= margin else { continue }
            pairs.append((top.sim, body, top.slot))
        }
        // Best pairs first; each body and each player used once.
        pairs.sort { $0.sim > $1.sim }
        var out: [Int: (player: Int, sim: Float)] = [:]
        var usedPlayers = Set<Int>()
        for p in pairs where out[p.body] == nil && !usedPlayers.contains(p.player) {
            out[p.body] = (player: p.player, sim: p.sim)
            usedPlayers.insert(p.player)
        }
        return out
    }
}
