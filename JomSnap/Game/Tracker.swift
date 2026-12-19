import CoreGraphics

/// Keeps each player matched to the same person from frame to frame, by position and body size.
struct Track {
    let id: Int
    var pose: Pose
    var lastSeen: Double
    /// The tracker's frame count when this track last matched a body.
    var lastFrame: Int
}

final class Tracker {
    private(set) var tracks: [Int: Track] = [:]
    /// People in frame that are not matched to a player this frame.
    private(set) var unassigned: [Pose] = []
    /// Camera frames tracked so far. How long someone has been lost is counted in frames, not seconds: when
    /// the main thread is busy for a moment (the first spoken line can hold it for seconds), no frames arrive,
    /// and counting that time would make every player "lost" at once.
    private(set) var frame = 0
    /// About a second of frames (30 a second; 24 when the phone is warm).
    static let shortGap = 30
    /// Seconds a pose stays usable after its track last matched a body. Longer than this and the
    /// player has probably moved, so drawing or judging them where they were would be wrong;
    /// about ten frames is enough to ride out a brief miss without showing a stale body.
    static let poseFreshness: Double = 0.35

    func reset() {
        tracks = [:]
        unassigned = []
    }

    /// `allowNew` is only true on the "Who's playing?" screen, where everyone in frame gets a track while their
    /// face is checked. Once the players are locked, nobody new gets a track, and a player lost for more than
    /// `shortGap` frames (about a second) is never picked back up by position: only `attach`, after face
    /// recognition found them, brings them back. So a stranger walking into the spot where a player vanished
    /// can't take over their score.
    func update(poses: [Pose], now: Double, allowNew: Bool, maxTracks: Int) {
        frame += 1
        let trackIDs = tracks.keys.sorted()
        // costs[i][j] is how far body j is from where track i last was (position, plus a little
        // for a change in body size), or nil if it's too far away to be the same person.
        let costs: [[CGFloat?]] = trackIDs.map { id in
            let tr = tracks[id]!
            let missed = frame - tr.lastFrame - 1
            // A moment out of view (a fast move, someone walking past) is still the same person.
            // While identifying, someone out of view for a while can come back from further away.
            let limit: CGFloat = missed <= Self.shortGap ? 0.22 : (allowNew ? 0.45 : 0)
            return poses.map { p in
                guard limit > 0 else { return nil }
                let d = hypot(p.center.x - tr.pose.center.x, p.center.y - tr.pose.center.y)
                let s = abs(p.height - tr.pose.height) / max(tr.pose.height, 0.05)
                let cost = d + 0.15 * s
                return cost < limit ? cost : nil
            }
        }

        // Choose the set of matches that pairs up the most tracks, and among those the closest
        // bodies overall. Taking the closest pair first could hand a body to one track and leave
        // another with nobody, even though a slightly worse pairing would have kept both. There
        // are at most 8 tracks, so trying every combination (remembering repeats) is cheap.
        // Bodies past the first 12 can't take a track; there are never that many people in frame,
        // and the cap keeps the combinations bounded whatever Vision hands back.
        let matchable = min(poses.count, 12)
        struct Plan {
            var matches = 0
            var cost: CGFloat = 0
            /// The body this track takes, or -1 if it sits this frame out.
            var pose = -1
        }
        var memo: [Int: Plan] = [:]
        func bestPlan(_ i: Int, _ used: Int) -> Plan {
            if i == trackIDs.count { return Plan() }
            let key = (i << matchable) | used
            if let hit = memo[key] { return hit }
            var best = bestPlan(i + 1, used)  // This track sits this frame out.
            best.pose = -1
            for j in 0..<matchable where used & (1 << j) == 0 {
                guard let c = costs[i][j] else { continue }
                let rest = bestPlan(i + 1, used | (1 << j))
                let candidate = Plan(matches: rest.matches + 1, cost: rest.cost + c, pose: j)
                if candidate.matches > best.matches
                    || (candidate.matches == best.matches && candidate.cost < best.cost) {
                    best = candidate
                }
            }
            memo[key] = best
            return best
        }

        var usedPoses = Set<Int>()
        var used = 0
        for i in trackIDs.indices {
            let plan = bestPlan(i, used)
            guard plan.pose >= 0 else { continue }
            used |= 1 << plan.pose
            usedPoses.insert(plan.pose)
            tracks[trackIDs[i]]?.pose = poses[plan.pose]
            tracks[trackIDs[i]]?.lastSeen = now
            tracks[trackIDs[i]]?.lastFrame = frame
        }

        var rest = poses.enumerated().filter { !usedPoses.contains($0.offset) }.map(\.element)
        rest.sort { $0.height > $1.height }
        unassigned = []
        for p in rest {
            if allowNew, tracks.count < maxTracks, p.isFullEnough, let id = (0..<maxTracks).first(where: { tracks[$0] == nil }) {
                tracks[id] = Track(id: id, pose: p, lastSeen: now, lastFrame: frame)
            } else if p.points.count >= 5 {
                // Five points is enough for a face (nose, eyes, ears), which is all finding a player again needs.
                unassigned.append(p)
            }
        }
    }

    /// Drops tracks that haven't matched anyone for more than `maxMissed` frames.
    func prune(maxMissed: Int) {
        tracks = tracks.filter { frame - $0.value.lastFrame <= maxMissed }
    }

    func keepOnly(_ ids: Set<Int>) {
        tracks = tracks.filter { ids.contains($0.key) }
    }

    /// Face recognition found two players' people the wrong way round: swap what each track follows.
    func swap(_ a: Int, _ b: Int) {
        guard let ta = tracks[a], let tb = tracks[b] else { return }
        tracks[a] = Track(id: a, pose: tb.pose, lastSeen: tb.lastSeen, lastFrame: tb.lastFrame)
        tracks[b] = Track(id: b, pose: ta.pose, lastSeen: ta.lastSeen, lastFrame: ta.lastFrame)
    }

    /// Face recognition found a lost player on a body nobody is following: the track follows that body again.
    /// `near` is where the body was when its face was checked (it may have moved a little since).
    /// False if the player was found some other way meanwhile, or the body is gone.
    @discardableResult
    func attach(_ id: Int, near: CGPoint, now: Double) -> Bool {
        guard let tr = tracks[id], frame - tr.lastFrame >= 5 else { return false }
        var best: (index: Int, d: CGFloat)?
        for (i, p) in unassigned.enumerated() {
            let d = hypot(p.center.x - near.x, p.center.y - near.y)
            if d < 0.15 && d < (best?.d ?? .greatestFiniteMagnitude) { best = (i, d) }
        }
        guard let best else { return false }
        tracks[id] = Track(id: id, pose: unassigned[best.index], lastSeen: now, lastFrame: frame)
        unassigned.remove(at: best.index)
        return true
    }

    /// Gives tracks new numbers (old → new) when the players are locked; tracks left out are dropped.
    func renumber(_ map: [Int: Int]) {
        var out: [Int: Track] = [:]
        for (old, new) in map {
            if let t = tracks[old] { out[new] = Track(id: new, pose: t.pose, lastSeen: t.lastSeen, lastFrame: t.lastFrame) }
        }
        tracks = out
    }
}

// MARK: - Body gestures

enum BodyGesture: Hashable {
    case handsUp, handsOnHead, tPose, armsCrossed
}

enum Gestures {
    static func bothHandsUp(_ p: Pose) -> Bool {
        guard let lw = p[.leftWrist], let rw = p[.rightWrist], let top = p.head ?? p.shoulderMid else { return false }
        return lw.y < top.y && rw.y < top.y
    }

    static func handsOnHead(_ p: Pose) -> Bool {
        guard let lw = p[.leftWrist], let rw = p[.rightWrist], let head = p.head, let sh = p.shoulderMid else { return false }
        let near = p.height * 0.16
        let lNear = hypot(lw.x - head.x, lw.y - head.y) < near
        let rNear = hypot(rw.x - head.x, rw.y - head.y) < near
        return lNear && rNear && lw.y < sh.y && rw.y < sh.y
    }

    static func tPose(_ p: Pose) -> Bool {
        guard let lw = p[.leftWrist], let rw = p[.rightWrist], let ls = p[.leftShoulder], let rs = p[.rightShoulder] else { return false }
        let tol = p.height * 0.07
        let reach = p.height * 0.25
        return abs(lw.y - ls.y) < tol && abs(rw.y - rs.y) < tol && abs(lw.x - ls.x) > reach && abs(rw.x - rs.x) > reach
    }

    /// Forearms crossed in a big X in front of the chest (the "time out" sign), used for pause.
    /// No game asks for this pose, and it has to be held, so it doesn't fire by accident.
    static func armsCrossed(_ p: Pose) -> Bool {
        guard let lw = p[.leftWrist], let rw = p[.rightWrist], let ls = p[.leftShoulder], let rs = p[.rightShoulder],
              let le = p[.leftElbow], let re = p[.rightElbow] else { return false }
        let h = p.height
        let shoulderY = (ls.y + rs.y) / 2
        // Each wrist has crossed past the middle to the other side of the body...
        let mid = (ls.x + rs.x) / 2
        let leftSide: CGFloat = ls.x < rs.x ? -1 : 1
        let lwCrossed = (lw.x - mid) * leftSide < -h * 0.02
        let rwCrossed = (rw.x - mid) * leftSide > h * 0.02
        // ...the elbows stay on their own side (so it's an X, not arms hanging down)...
        let elbowsOut = (le.x - mid) * leftSide > 0 && (re.x - mid) * leftSide < 0
        // ...and the wrists are up in front of the chest or face, not down at the waist.
        let wristsHigh = lw.y < shoulderY + h * 0.22 && rw.y < shoulderY + h * 0.22
            && lw.y > shoulderY - h * 0.25 && rw.y > shoulderY - h * 0.25
        return lwCrossed && rwCrossed && elbowsOut && wristsHigh
    }

    static func isActive(_ g: BodyGesture, _ p: Pose) -> Bool {
        switch g {
        case .handsUp: return bothHandsUp(p)
        case .handsOnHead: return handsOnHead(p)
        case .tPose: return tPose(p)
        case .armsCrossed: return armsCrossed(p)
        }
    }

    /// Where the main player's pointing hand really is (camera coordinates), or nil if it isn't up.
    /// The right hand, or the left one if the right can't be seen. The point sits a little past the wrist,
    /// toward the fingers. The forearm has to be raised (wrist above the elbow), so a hand resting at
    /// someone's side never picks anything by accident.
    static func pointingHand(_ p: Pose, mirrored: Bool) -> CGPoint? {
        // A mirrored picture swaps which side Vision calls right and left.
        let right: (Joint, Joint) = mirrored ? (.leftWrist, .leftElbow) : (.rightWrist, .rightElbow)
        let left: (Joint, Joint) = mirrored ? (.rightWrist, .rightElbow) : (.leftWrist, .leftElbow)
        // The left hand only takes over when the right one isn't seen at all.
        let (w, e) = p[right.0] != nil ? right : left
        guard let wrist = p[w] else { return nil }
        guard let elbow = p[e] else { return wrist }
        guard wrist.y < elbow.y + p.height * 0.02 else { return nil }
        return CGPoint(x: wrist.x + (wrist.x - elbow.x) * 0.3, y: wrist.y + (wrist.y - elbow.y) * 0.3)
    }
}
