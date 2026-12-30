import Photos
import SwiftUI
import UIKit

/// A snap kept on this iPhone: the finished picture, with its shapes, outlines and points already drawn in.
struct SavedSnap: Codable, Identifiable, Equatable {
    let id: UUID
    let title: String
    let date: Date
    /// The picture's file name (HEIC, or JPEG if HEIC encoding failed).
    let file: String
    var bytes = 0
}

/// Every snap ever taken, kept between sessions until the player deletes it (Kelvin, 2026-12-30: "make sure all
/// snap images are kept in the game between sessions"). Pictures live as files in Application Support/Snaps, each
/// with a small copy for the gallery grid and a note of its title and date. There is no central list to go
/// wrong: the folder is the list. Snaps are stored as finished pictures, not as shapes to draw again, so
/// old ones keep looking right when the games change.
/// Use it from the main thread; files are read and written on its own queue.
final class SnapStore: ObservableObject {
    static let shared = SnapStore()

    /// Newest first.
    @Published private(set) var snaps: [SavedSnap] = []
    /// False for a moment at launch, while the folder is read.
    @Published private(set) var loaded = false

    private let folder: URL
    private var smallFolder: URL { folder.appendingPathComponent("small") }
    private let files = DispatchQueue(label: "jomsnap.snaps", qos: .utility)
    private let reading = DispatchQueue(label: "jomsnap.snaps.small", qos: .userInitiated)
    private let smallCache = NSCache<NSUUID, UIImage>()

    private init() {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        folder = support.appendingPathComponent("Snaps")
        smallCache.countLimit = 200
        files.async { [self] in
            try? FileManager.default.createDirectory(at: smallFolder, withIntermediateDirectories: true)
            let found = readFolder()
            DispatchQueue.main.async {
                // A round may have finished while the folder was being read.
                let known = Set(self.snaps.map(\.id))
                self.snaps = (self.snaps + found.filter { !known.contains($0.id) }).sorted { $0.date > $1.date }
                self.loaded = true
            }
        }
    }

    var totalBytes: Int { snaps.reduce(0) { $0 + $1.bytes } }

    private func url(_ snap: SavedSnap) -> URL { folder.appendingPathComponent(snap.file) }
    private func noteURL(_ id: UUID) -> URL { folder.appendingPathComponent("\(id.uuidString).json") }
    private func smallURL(_ id: UUID) -> URL { smallFolder.appendingPathComponent("\(id.uuidString).jpg") }

    private func readFolder() -> [SavedSnap] {
        let keys: [URLResourceKey] = [.fileSizeKey, .contentModificationDateKey]
        let all = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: keys)) ?? []
        var out: [SavedSnap] = []
        for picture in all where ["heic", "jpg"].contains(picture.pathExtension) {
            guard let id = UUID(uuidString: picture.deletingPathExtension().lastPathComponent) else { continue }
            let info = try? picture.resourceValues(forKeys: Set(keys))
            // A picture whose note is missing or damaged still shows, with the file's own date.
            var snap = (try? Data(contentsOf: noteURL(id))).flatMap { try? JSONDecoder().decode(SavedSnap.self, from: $0) }
                ?? SavedSnap(id: id, title: "Snapshot", date: info?.contentModificationDate ?? Date(), file: picture.lastPathComponent)
            snap.bytes = info?.fileSize ?? 0
            out.append(snap)
        }
        return out
    }

    // MARK: - Adding and deleting

    /// Keeps a finished picture. `done` says whether it is safely on the phone.
    func add(_ picture: UIImage, id: UUID, title: String, date: Date, done: @escaping (Bool) -> Void) {
        files.async { [self] in
            var saved: SavedSnap?
            do {
                let heic = picture.heicData()
                guard let data = heic ?? picture.jpegData(compressionQuality: 0.9) else { throw CocoaError(.fileWriteUnknown) }
                let snap = SavedSnap(id: id, title: title, date: date, file: "\(id.uuidString).\(heic == nil ? "jpg" : "heic")", bytes: data.count)
                try data.write(to: url(snap), options: .atomic)
                saved = snap
                // The picture is safe now. Without these two it still shows, with a plain title.
                try JSONEncoder().encode(snap).write(to: noteURL(id), options: .atomic)
                _ = makeSmall(picture, id: id)
            } catch {
                Diagnostics.log("Snap not \(saved == nil ? "kept" : "fully kept"): \(error.localizedDescription)")
            }
            DispatchQueue.main.async {
                if let saved {
                    self.snaps.append(saved)
                    self.snaps.sort { $0.date > $1.date }
                }
                done(saved != nil)
            }
        }
    }

    /// Deletes snaps from the phone for good. `done` gets how many could not be deleted.
    func delete(_ ids: Set<UUID>, done: ((Int) -> Void)? = nil) {
        let doomed = snaps.filter { ids.contains($0.id) }
        files.async { [self] in
            var gone: Set<UUID> = []
            for snap in doomed {
                try? FileManager.default.removeItem(at: url(snap))
                // Only a picture that is really gone leaves the gallery.
                guard !FileManager.default.fileExists(atPath: url(snap).path) else { continue }
                try? FileManager.default.removeItem(at: noteURL(snap.id))
                try? FileManager.default.removeItem(at: smallURL(snap.id))
                gone.insert(snap.id)
            }
            DispatchQueue.main.async {
                self.snaps.removeAll { gone.contains($0.id) }
                for id in gone { self.smallCache.removeObject(forKey: id as NSUUID) }
                done?(doomed.count - gone.count)
            }
        }
    }

    // MARK: - Pictures

    /// The full picture, read and decoded off the main thread.
    func picture(_ snap: SavedSnap) async -> UIImage? {
        await withCheckedContinuation { reply in
            reading.async { [self] in
                let image = UIImage(contentsOfFile: url(snap).path)
                reply.resume(returning: image?.preparingForDisplay() ?? image)
            }
        }
    }

    /// The small picture for the gallery grid, made again from the full one if it is missing.
    func small(_ snap: SavedSnap) async -> UIImage? {
        if let hit = smallCache.object(forKey: snap.id as NSUUID) { return hit }
        return await withCheckedContinuation { reply in
            reading.async { [self] in
                let kept = UIImage(contentsOfFile: smallURL(snap.id).path)
                let image = kept?.preparingForDisplay() ?? kept
                    ?? UIImage(contentsOfFile: url(snap).path).flatMap { makeSmall($0, id: snap.id) }
                if let image { smallCache.setObject(image, forKey: snap.id as NSUUID) }
                reply.resume(returning: image)
            }
        }
    }

    private func makeSmall(_ picture: UIImage, id: UUID) -> UIImage? {
        let k = min(1, 640 / max(1, max(picture.size.width, picture.size.height) * picture.scale)) * picture.scale
        let size = CGSize(width: picture.size.width * k, height: picture.size.height * k)
        guard let small = picture.preparingThumbnail(of: size) else { return nil }
        try? small.jpegData(compressionQuality: 0.8)?.write(to: smallURL(id), options: .atomic)
        return small
    }

    // MARK: - Saving to Photos

    enum PhotosResult {
        /// The snaps now in Photos, and those that couldn't be saved.
        case finished(saved: Set<UUID>, failed: Set<UUID>)
        case noAccess
    }

    /// Copies snaps to the iPhone's Photos, with the date they were taken. The files go over as they are, a few
    /// at a time, so hundreds of pictures don't fill the memory. `progress` gets how many are done.
    func saveToPhotos(_ ids: Set<UUID>, progress: @escaping (Int) -> Void = { _ in }, done: @escaping (PhotosResult) -> Void) {
        // Oldest first, so they land in Photos in the order they were played.
        let list = snaps.filter { ids.contains($0.id) }.sorted { $0.date < $1.date }
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
            DispatchQueue.main.async {
                guard status == .authorized || status == .limited else { done(.noAccess); return }
                let groups = stride(from: 0, to: list.count, by: 10).map { Array(list[$0..<min($0 + 10, list.count)]) }
                self.saveGroups(groups, saved: [], failed: [], progress: progress, done: done)
            }
        }
    }

    private func saveGroups(_ groups: [[SavedSnap]], saved: Set<UUID>, failed: Set<UUID>,
                            progress: @escaping (Int) -> Void, done: @escaping (PhotosResult) -> Void) {
        guard let group = groups.first else { done(.finished(saved: saved, failed: failed)); return }
        var rest = Array(groups.dropFirst())
        let sources = group.map { (url: url($0), date: $0.date) }
        PHPhotoLibrary.shared().performChanges({
            for s in sources {
                let request = PHAssetCreationRequest.forAsset()
                request.creationDate = s.date
                request.addResource(with: .photo, fileURL: s.url, options: nil)
            }
        }, completionHandler: { ok, error in
            DispatchQueue.main.async {
                var saved = saved, failed = failed
                if ok {
                    saved.formUnion(group.map(\.id))
                } else if group.count > 1 {
                    // Photos takes a group whole or not at all: try one by one, so one bad picture can't stop the rest.
                    rest.insert(contentsOf: group.map { [$0] }, at: 0)
                } else {
                    failed.formUnion(group.map(\.id))
                    Diagnostics.log("Snap not saved to Photos: \(error?.localizedDescription ?? "no reason given")")
                }
                progress(saved.count + failed.count)
                self.saveGroups(rest, saved: saved, failed: failed, progress: progress, done: done)
            }
        })
    }
}
