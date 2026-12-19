import SwiftUI
import UIKit
import Vision

/// A saved player: name, color, profile picture and face signatures used to recognize them in frame.
/// Profiles are opt-in and stay on this iPhone (Application Support), never uploaded.
struct Profile: Codable, Identifiable, Equatable {
    let id: UUID
    var name: String
    var colorIndex: Int
    /// The profile picture: HEIC since 1.9 (smaller and sharper), JPEG in older saves. Both decode the same.
    var photo: Data
    /// Old (1.7.0) Vision feature prints. No longer used; kept so older saved files still load.
    var prints: [Data]
    var created: Date
    /// Face signatures from the face-recognition model, profile photo first (a few angles and lighting).
    /// Optional so profiles saved by 1.7.0 still decode; those are rebuilt from the photo on launch.
    var embeddings: [[Float]]?

    var image: CGImage? { UIImage(data: photo)?.cgImage }
    var color: Color { PlayerPalette.color(colorIndex) }
    var signatures: [[Float]] { embeddings ?? [] }
}

final class ProfileStore: ObservableObject {
    static let shared = ProfileStore()

    /// Saved profiles in priority order (first = highest). The highest-priority person in frame is the
    /// main player, who runs the game with gestures. Reordered by drag and drop on the Profiles screen.
    @Published private(set) var profiles: [Profile] = []

    /// Cosine similarity a player's face must reach to pair with a profile at setup. Matching is a best
    /// overall pairing between the people in frame and the saved profiles, so this only rules out strangers.
    /// The model gives about 0.6 to 0.9 for the same person and under 0.35 for different people.
    static let matchThreshold: Float = 0.45
    /// Stricter bar for fixing who is who at a snapshot: the face must clearly be this profile.
    static let sureThreshold: Float = 0.6
    private static let maxSignatures = 10

    /// Decoded profile pictures, so the bubbles and tags don't decode the photo again on every redraw.
    private var imageCache: [UUID: CGImage] = [:]
    private let cacheLock = NSLock()

    /// The profile's picture, decoded once and kept.
    func image(for profile: Profile) -> CGImage? {
        cacheLock.lock(); defer { cacheLock.unlock() }
        if let cached = imageCache[profile.id] { return cached }
        guard let ui = UIImage(data: profile.photo) else { return nil }
        let image = (ui.preparingForDisplay() ?? ui).cgImage ?? ui.cgImage
        imageCache[profile.id] = image
        return image
    }

    private func forgetImages(_ ids: Set<UUID>? = nil) {
        cacheLock.lock(); defer { cacheLock.unlock() }
        if let ids { for id in ids { imageCache[id] = nil } } else { imageCache = [:] }
    }

    /// HEIC keeps more detail than JPEG at a smaller size; JPEG only if HEIC encoding fails.
    private static func encode(_ photo: CGImage) -> Data? {
        let ui = UIImage(cgImage: photo)
        return ui.heicData() ?? ui.jpegData(compressionQuality: 0.9)
    }

    private let url: URL = {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("profiles.json")
    }()

    private init() {
        if let data = try? Data(contentsOf: url), let list = try? JSONDecoder().decode([Profile].self, from: data) {
            profiles = list
        }
        upgradeOldProfiles()
    }

    /// How alike a set of face signatures is to a profile: for each signature, the similarity to the profile's
    /// closest one, then the median (steady against one bad frame). Higher is better; nil if nothing to compare.
    func similarity(_ sigs: [[Float]], to profile: Profile) -> Float? {
        let refs = profile.signatures
        guard !refs.isEmpty, !sigs.isEmpty else { return nil }
        var best: [Float] = []
        for x in sigs {
            var top: Float = -1
            for y in refs { top = max(top, FaceRecognizer.similarity(x, y)) }
            best.append(top)
        }
        best.sort()
        return best[best.count / 2]
    }

    /// Profiles saved by 1.7.0 only have old Vision prints. Rebuild their signatures from the saved photo
    /// so they work with the new model without anyone re-taking their picture.
    private func upgradeOldProfiles() {
        let todo = profiles.filter { $0.signatures.isEmpty }
        guard !todo.isEmpty else { return }
        DispatchQueue.global(qos: .utility).async {
            guard FaceRecognizer.shared.isAvailable else { return }
            var found: [UUID: [Float]] = [:]
            for p in todo {
                if let img = p.image, let shot = VisionJobs.profileShot(image: img) { found[p.id] = shot.signature }
            }
            DispatchQueue.main.async {
                for (id, sig) in found { self.learn(id, signature: sig) }
            }
        }
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(profiles) else { return }
        try? data.write(to: url, options: [.atomic, .completeFileProtection])
    }

    @discardableResult
    func add(name: String, photo: CGImage, signatures: [[Float]]) -> Profile {
        let data = Self.encode(photo) ?? Data()
        let used = Set(profiles.map(\.colorIndex))
        let color = (0..<PlayerPalette.colors.count).first { !used.contains($0) } ?? profiles.count % PlayerPalette.colors.count
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let p = Profile(id: UUID(), name: trimmed.isEmpty ? "Player \(profiles.count + 1)" : String(trimmed.prefix(14)),
                        colorIndex: color, photo: data, prints: [], created: Date(),
                        embeddings: Array(signatures.prefix(Self.maxSignatures)))
        profiles.append(p)
        save()
        return p
    }

    func rename(_ id: UUID, to name: String) {
        guard let i = profiles.firstIndex(where: { $0.id == id }) else { return }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        profiles[i].name = String(trimmed.prefix(14))
        save()
    }

    /// Drag and drop on the Profiles screen: changes who has priority as main player.
    func move(fromOffsets source: IndexSet, toOffset destination: Int) {
        profiles.move(fromOffsets: source, toOffset: destination)
        save()
    }

    /// Drag and drop on the players screen: puts a profile at a new spot in the priority order.
    func move(_ id: UUID, to index: Int) {
        guard let from = profiles.firstIndex(where: { $0.id == id }) else { return }
        let p = profiles.remove(at: from)
        profiles.insert(p, at: max(0, min(profiles.count, index)))
        save()
    }

    /// A retaken profile picture. Its face signature becomes the new anchor (first in the list).
    func updatePhoto(_ id: UUID, photo: CGImage, signature: [Float]) {
        guard let i = profiles.firstIndex(where: { $0.id == id }) else { return }
        profiles[i].photo = Self.encode(photo) ?? profiles[i].photo
        forgetImages([id])
        var list = profiles[i].signatures
        list.insert(signature, at: 0)
        profiles[i].embeddings = Array(list.prefix(Self.maxSignatures))
        save()
    }

    /// 0 is the highest priority. Nil for guests.
    func priority(of id: UUID?) -> Int? {
        guard let id else { return nil }
        return profiles.firstIndex { $0.id == id }
    }

    func delete(_ ids: Set<UUID>) {
        profiles.removeAll { ids.contains($0.id) }
        forgetImages(ids)
        save()
    }

    func deleteAll() {
        profiles = []
        forgetImages()
        try? FileManager.default.removeItem(at: url)
    }

    /// Adds a fresh signature so recognition keeps up with new haircuts, glasses and lighting.
    /// The first one (from the profile photo) is always kept as an anchor.
    func learn(_ id: UUID, signature: [Float]) {
        guard let i = profiles.firstIndex(where: { $0.id == id }) else { return }
        var list = profiles[i].signatures
        list.append(signature)
        if list.count > Self.maxSignatures { list.remove(at: 1) }
        profiles[i].embeddings = list
        save()
    }

    func profile(_ id: UUID?) -> Profile? {
        guard let id else { return nil }
        return profiles.first { $0.id == id }
    }
}
