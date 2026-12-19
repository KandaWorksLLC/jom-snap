import CoreGraphics

/// Keeps each player matched to the same person from frame to frame, by position and body size.
struct Track {
    let id: Int
    var pose: Pose
    var lastSeen: Double
}

final class Tracker {
    private(set) var tracks: [Int: Track] = [:]
    /// People in frame that are not matched to a player this frame.
    private(set) var unassigned: [Pose] = []

    func reset() {
        tracks = [:]
        unassigned = []
    }

    func update(poses: [Pose], now: Double, allowNew: Bool, maxTracks: Int, allowFarRejoin: Bool) {
        // Cost of matching each track to each pose (nil = too far to be the same person).
        // A fresh track only matches nearby; someone out of view for a while may rejoin from
        // further away, but only in setup/scoreboard — mid-round a far match is track stealing.
        let trackIDs = tracks.keys.sorted()
        var costs: [[CGFloat?]] = []
        for id in trackIDs {
            guard let tr = tracks[id] else { costs.append(Array(repeating: nil, count: poses.count)); continue }
            let age = now - tr.lastSeen
            let limit: CGFloat = age > 1.0 ? (allowFarRejoin ? 0.45 : 0.25) : 0.18
            costs.append(poses.map { p in
                let d = hypot(p.center.x - tr.pose.center.x, p.center.y - tr.pose.center.y)
                let s = abs(p.height - tr.pose.height) / max(tr.pose.height, 0.05)
                let cost = d + 0.15 * s
                return cost < limit ? cost : nil
            })
        }

        // Best assignment overall (most matches, then lowest total cost), not greedy:
        // greedy lets one track steal a pose another track needs when players cross.
        // At most 4 tracks x 6 poses, so brute force is trivial.
        var best: [(track: Int, pose: Int)] = []
        var bestCost = CGFloat.greatestFiniteMagnitude
        func search(_ ti: Int, _ usedPoses: Int, _ pairs: [(track: Int, pose: Int)], _ cost: CGFloat) {
            if ti == trackIDs.count {
                if pairs.count > best.count || (pairs.count == best.count && cost < bestCost) {
                    best = pairs
                    bestCost = cost
                }
                return
            }
            search(ti + 1, usedPoses, pairs, cost)
            for pi in poses.indices where usedPoses & (1 << pi) == 0 {
                if let c = costs[ti][pi] {
                    search(ti + 1, usedPoses | (1 << pi), pairs + [(track: trackIDs[ti], pose: pi)], cost + c)
                }
            }
        }
        search(0, 0, [], 0)

        var usedPoses = Set<Int>()
        for pair in best {
            usedPoses.insert(pair.pose)
            tracks[pair.track]?.pose = poses[pair.pose]
            tracks[pair.track]?.lastSeen = now
        }

        var rest = poses.enumerated().filter { !usedPoses.contains($0.offset) }.map(\.element)
        rest.sort { $0.height > $1.height }
        unassigned = []
        for p in rest {
            if allowNew, tracks.count < maxTracks, p.isFullEnough, let id = (0..<maxTracks).first(where: { tracks[$0] == nil }) {
                tracks[id] = Track(id: id, pose: p, lastSeen: now)
            } else if p.isFullEnough {
                unassigned.append(p)
            }
        }
    }

    func prune(now: Double, maxAge: Double) {
        tracks = tracks.filter { now - $0.value.lastSeen <= maxAge }
    }

    func keepOnly(_ ids: Set<Int>) {
        tracks = tracks.filter { ids.contains($0.key) }
    }

    func remove(_ ids: Set<Int>) {
        tracks = tracks.filter { !ids.contains($0.key) }
    }

    /// Adds a new player track for a person who joined mid-match.
    func add(pose: Pose, now: Double, maxTracks: Int) -> Int? {
        guard let id = (0..<maxTracks).first(where: { tracks[$0] == nil }) else { return nil }
        tracks[id] = Track(id: id, pose: pose, lastSeen: now)
        return id
    }
}

// MARK: - Body gestures

enum BodyGesture: Hashable {
    case handsUp, handsOnHead, tPose
}

enum Gestures {
    /// Both wrists well above the head. The margin keeps this mutually exclusive with
    /// handsOnHead, so holding the pause pose can't auto-resume (and vice versa).
    static func bothHandsUp(_ p: Pose) -> Bool {
        guard let lw = p[.leftWrist], let rw = p[.rightWrist], let top = p.head ?? p.shoulderMid else { return false }
        let above = top.y - p.height * 0.10
        return lw.y < above && rw.y < above
    }

    /// Both wrists beside/on the head, not raised above it — shielding your head or grabbing
    /// a high star with both hands must not pause the game.
    static func handsOnHead(_ p: Pose) -> Bool {
        guard let lw = p[.leftWrist], let rw = p[.rightWrist], let head = p.head, let sh = p.shoulderMid else { return false }
        let near = p.height * 0.16
        let lNear = hypot(lw.x - head.x, lw.y - head.y) < near
        let rNear = hypot(rw.x - head.x, rw.y - head.y) < near
        let notRaised = lw.y >= head.y - p.height * 0.03 && rw.y >= head.y - p.height * 0.03
        return lNear && rNear && notRaised && lw.y < sh.y && rw.y < sh.y
    }

    static func tPose(_ p: Pose) -> Bool {
        guard let lw = p[.leftWrist], let rw = p[.rightWrist], let ls = p[.leftShoulder], let rs = p[.rightShoulder] else { return false }
        let tol = p.height * 0.07
        let reach = p.height * 0.25
        return abs(lw.y - ls.y) < tol && abs(rw.y - rs.y) < tol && abs(lw.x - ls.x) > reach && abs(rw.x - rs.x) > reach
    }

    static func isActive(_ g: BodyGesture, _ p: Pose) -> Bool {
        switch g {
        case .handsUp: return bothHandsUp(p)
        case .handsOnHead: return handsOnHead(p)
        case .tPose: return tPose(p)
        }
    }

    /// A wrist raised above its shoulder (starts the menu cursor).
    static func raisedWrist(_ p: Pose) -> CGPoint? {
        var best: CGPoint?
        if let w = p[.leftWrist], let s = p[.leftShoulder], w.y < s.y { best = w }
        if let w = p[.rightWrist], let s = p[.rightShoulder], w.y < s.y, w.y < (best?.y ?? 2) { best = w }
        return best
    }

    /// The higher wrist while it is above the hips (keeps the cursor going once started).
    static func activeWrist(_ p: Pose) -> CGPoint? {
        guard let hip = p.hipMid else { return raisedWrist(p) }
        let wrists = [p[.leftWrist], p[.rightWrist]].compactMap { $0 }.filter { $0.y < hip.y - 0.02 }
        return wrists.min(by: { $0.y < $1.y })
    }

    /// Maps a wrist to a screen position relative to the body, so a player far from the camera can still reach every tile.
    static func cursor(for wrist: CGPoint, in p: Pose) -> CGPoint? {
        guard let sm = p.shoulderMid, let hm = p.hipMid else { return nil }
        let torso = max(0.04, hm.y - sm.y)
        let dx = (wrist.x - sm.x) / torso
        let dy = (wrist.y - sm.y) / torso
        return CGPoint(x: min(1, max(0, 0.5 + dx * 0.33)), y: min(1, max(0, 0.45 + dy * 0.45)))
    }
}
