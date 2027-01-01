import CoreGraphics
import Foundation

/// One body followed from frame to frame.
struct Track {
    let id: Int
    var pose: Pose
    var lastSeen: Double
    /// The tracker's frame count when this track last matched a body.
    var lastFrame: Int
    /// The frame this body was first seen.
    var born: Int
    /// Smoothed body height, and movement per frame (picture units).
    var size: CGFloat
    var velocity = CGVector.zero
    /// What this body wears. For a locked player the first look is the one from "Who's playing?"; more are
    /// added when the same person looks different (turned around, a jacket opened).
    var looks: [ClothesPrint] = []
    /// The last frame another body was close by. Only then can two people get mixed up.
    var crowdedAt = -1000
    /// How well the clothes matched the last time they were seen.
    var lastLike: Float = 0
    /// Frames in a row that the clothes looked like someone else's.
    var doubt = 0
    /// Frames in a row that the clothes looked new with nobody else near.
    var fresh = 0
    /// A lost player: the unfollowed body wearing their clothes, and for how many frames in a row.
    var lead: (body: Int, frames: Int)?

    init(id: Int, pose: Pose, now: Double, frame: Int) {
        self.id = id
        self.pose = pose
        lastSeen = now
        lastFrame = frame
        born = frame
        size = Track.clampSize(pose.height)
        if let c = pose.clothes { looks = [c] }
    }

    static func clampSize(_ h: CGFloat) -> CGFloat { min(1, max(0.12, h)) }

    /// How well a body's clothes match, 0...1. Nil when either can't be told.
    func likeness(_ p: Pose) -> Float? {
        guard let c = p.clothes, !looks.isEmpty else { return nil }
        return looks.map { $0.similarity(c) }.max()
    }

    /// This track carries on with the body another track was following.
    mutating func follow(_ o: Track) {
        pose = o.pose
        lastSeen = o.lastSeen
        lastFrame = o.lastFrame
        size = o.size
        velocity = o.velocity
        doubt = 0
        fresh = 0
        lead = nil
    }
}

/// Keeps each player matched to the same person from frame to frame, by where they are, how they move, how
/// tall they are and what they wear.
///
/// Everybody in view is followed, spectators too (`others`, never shown): someone walking past keeps their own
/// track, so they can't take over a player's. Before, only players were followed, and the body nearest to a
/// hidden player got their track, which went wrong most of the time with a crowd behind the game.
final class Tracker {
    private(set) var tracks: [Int: Track] = [:]
    /// People in view who aren't playing. Ids start at `firstOther`.
    private(set) var others: [Int: Track] = [:]
    private static let firstOther = 100
    private var nextOther = Tracker.firstOther
    /// Bodies in the last frame that no player is following.
    private(set) var unassigned: [Pose] = []
    /// Camera frames tracked so far. How long someone has been lost is counted in frames, not seconds: when
    /// the main thread is busy for a moment (the first spoken line can hold it for seconds), no frames arrive,
    /// and counting that time would make every player "lost" at once.
    private(set) var frame = 0
    /// About a second of frames (30 a second; 24 when the phone is warm).
    static let shortGap = 30
    /// Lost this long (about 8 seconds), clothes alone no longer bring a player back: by then someone else in
    /// the same colors may have walked in. Their face still does.
    static let clothesGap = 240
    /// Clothes less alike than this are someone else's.
    static let otherClothes: Float = 0.45
    private var aspect: CGFloat = 16.0 / 9.0
    /// Players found again by their clothes since the engine last asked, for the log.
    private(set) var foundByClothes: [Int] = []

    func reset() {
        tracks = [:]
        others = [:]
        unassigned = []
        foundByClothes = []
    }

    func takeFoundByClothes() -> [Int] {
        defer { foundByClothes = [] }
        return foundByClothes
    }

    /// `allowNew` is only true on the "Who's playing?" screen, where everyone in frame gets a track while their
    /// face is checked. Once the players are locked, nobody new gets one. A player lost for more than
    /// `shortGap` frames (about a second) is never picked up again by position alone: their clothes
    /// (`refindByClothes`) or their face (`attach`) have to say it's them.
    func update(poses: [Pose], now: Double, allowNew: Bool, maxTracks: Int, aspect: CGFloat = 16.0 / 9.0) {
        frame += 1
        self.aspect = aspect
        let all = Array(tracks.values) + Array(others.values)
        let picked = match(all, poses, allowNew: allowNew)

        var usedPoses = Set<Int>()
        for (t, pi) in zip(all, picked) {
            guard let pi else { continue }
            usedPoses.insert(pi)
            var tr = t
            step(&tr, to: poses[pi], now: now)
            if tracks[t.id] != nil { tracks[t.id] = tr } else { others[t.id] = tr }
        }

        var rest = poses.enumerated().filter { !usedPoses.contains($0.offset) }.map(\.element)
        rest.sort { $0.height > $1.height }
        if allowNew {
            // Whoever isn't tracked yet gets a free place, tallest first.
            let waiting = others.values.filter { $0.lastFrame == frame && $0.pose.isFullEnough }.sorted { $0.size > $1.size }
            for o in waiting {
                guard tracks.count < maxTracks, let id = freeSlot(maxTracks) else { break }
                others[o.id] = nil
                var t = Track(id: id, pose: o.pose, now: now, frame: frame)
                t.looks = o.looks
                tracks[id] = t
            }
        }
        for p in rest {
            if allowNew, tracks.count < maxTracks, p.isFullEnough, let id = freeSlot(maxTracks) {
                tracks[id] = Track(id: id, pose: p, now: now, frame: frame)
            } else {
                others[nextOther] = Track(id: nextOther, pose: p, now: now, frame: frame)
                nextOther += 1
            }
        }
        others = others.filter { frame - $0.value.lastFrame <= 20 }

        markCrowds(poses)
        if !allowNew {
            checkClothes(now: now)
            refindByClothes()
        }
        learnClothes(locked: !allowNew)
        // Five points is enough for a face (nose, eyes, ears), which is all finding a player again needs.
        unassigned = others.values.filter { $0.lastFrame == frame && $0.pose.points.count >= 5 }.sorted { $0.size > $1.size }.map(\.pose)
    }

    private func freeSlot(_ count: Int) -> Int? { (0..<count).first { tracks[$0] == nil } }

    // MARK: Matching

    private static let torso: [Joint] = [.neck, .leftShoulder, .rightShoulder, .root, .leftHip, .rightHip]

    /// How far apart two poses are, in picture heights: the torso joints both of them show, so a joint that
    /// comes and goes doesn't look like a jump. `ahead` moves the first pose along first.
    private func distance(_ a: Pose, _ b: Pose, ahead: CGVector = .zero) -> CGFloat {
        var sum: CGFloat = 0, n: CGFloat = 0
        for j in Self.torso {
            guard let p = a[j], let q = b[j] else { continue }
            sum += hypot((q.x - p.x - ahead.dx) * aspect, q.y - p.y - ahead.dy)
            n += 1
        }
        if n >= 2 { return sum / n }
        return hypot((b.center.x - a.center.x - ahead.dx) * aspect, b.center.y - a.center.y - ahead.dy)
    }

    /// The best overall pairing of tracks and bodies: for each track, the index of its body or nil.
    private func match(_ list: [Track], _ poses: [Pose], allowNew: Bool) -> [Int?] {
        guard !list.isEmpty, !poses.isEmpty else { return Array(repeating: nil, count: list.count) }
        let never = 1000.0
        var costs: [[Double]] = []
        for (row, t) in list.enumerated() {
            let gap = frame - t.lastFrame               // 1 = seen in the last frame
            let isPlayer = t.id < Self.firstOther
            var line = Array(repeating: never, count: poses.count + list.count)
            // Every track may also match nothing, through a column of its own.
            line[poses.count + row] = isPlayer ? 1.6 : 1.1
            // Reach in body heights: a little more for every frame out of view.
            var reach = min(0.9, 0.3 + 0.05 * CGFloat(gap - 1))
            if gap > Self.shortGap { reach = isPlayer && allowNew ? 1.2 : 0 }
            if reach > 0 {
                let steps = CGFloat(min(gap, 6))
                let ahead = CGVector(dx: t.velocity.dx * steps, dy: t.velocity.dy * steps)
                for (pi, p) in poses.enumerated() {
                    let d = min(distance(t.pose, p, ahead: ahead), distance(t.pose, p) + 0.02) / t.size
                    guard d < reach else { continue }
                    let like = t.likeness(p)
                    // Hidden for a moment, then a body in other clothes in the same place: not them.
                    if gap > 2, let like, like < Self.otherClothes { continue }
                    let taller = abs(log(Double(Track.clampSize(p.height) / t.size)))
                    line[pi] = Double(d) + 0.25 * min(1, taller) + 0.4 * Double(1 - (like ?? 0.6))
                }
            }
            costs.append(line)
        }
        return Assignment.solve(costs).map { $0 < poses.count ? $0 : nil }.enumerated().map { i, p in
            p.flatMap { costs[i][$0] < never ? $0 : nil }
        }
    }

    private func step(_ t: inout Track, to p: Pose, now: Double) {
        // Back from being hidden, or suddenly in other colors: maybe someone else, so the clothes get checked.
        let like = t.likeness(p)
        if t.lastFrame < frame - 1 || (like ?? 1) < min(0.6, t.lastLike - 0.2) { t.crowdedAt = frame }
        if let like { t.lastLike = like }
        if t.lastFrame == frame - 1 {
            let dx = p.center.x - t.pose.center.x, dy = p.center.y - t.pose.center.y
            t.velocity = CGVector(dx: t.velocity.dx * 0.6 + dx * 0.4, dy: t.velocity.dy * 0.6 + dy * 0.4)
        } else {
            t.velocity = .zero
        }
        t.size += (Track.clampSize(p.height) - t.size) * 0.1
        t.pose = p
        t.lastSeen = now
        t.lastFrame = frame
        t.lead = nil
    }

    // MARK: Clothes

    private func markCrowds(_ poses: [Pose]) {
        func near(_ t: Track) -> Bool {
            // The body itself is one of these.
            poses.filter { hypot(($0.center.x - t.pose.center.x) * aspect, $0.center.y - t.pose.center.y) < t.size * 0.45 }.count > 1
        }
        for (id, t) in tracks where t.lastFrame == frame && near(t) { tracks[id]?.crowdedAt = frame }
        for (id, t) in others where t.lastFrame == frame && near(t) { others[id]?.crowdedAt = frame }
    }

    /// After people crossed, the clothes show whether everyone still has their own body.
    private func checkClothes(now: Double) {
        for id in tracks.keys.sorted() {
            guard let t = tracks[id], t.lastFrame == frame, let like = t.likeness(t.pose) else { continue }
            // Alone the whole time: it's still them, whatever the light does to the colors.
            guard frame - t.crowdedAt < 60 || t.doubt > 0, like < 0.6 else {
                tracks[id]?.doubt = 0
                continue
            }
            // Someone else in view who wears this player's clothes clearly better.
            var best: (id: Int, like: Float)?
            for o in Array(others.values) + Array(tracks.values) where o.id != id && o.lastFrame == frame {
                guard let l = t.likeness(o.pose), l > max(0.7, like + 0.25), l > (best?.like ?? 0),
                      distance(t.pose, o.pose) < t.size * 3 else { continue }
                // Another player only gives up their body if it isn't theirs by its clothes.
                if o.id < Self.firstOther, let own = o.likeness(o.pose), own > l - 0.2 { continue }
                best = (o.id, l)
            }
            guard best != nil || like < Self.otherClothes - 0.05 else {
                tracks[id]?.doubt = 0
                continue
            }
            tracks[id]?.doubt += 1
            let doubt = t.doubt + 1
            if let best, doubt >= 6 {
                if best.id < Self.firstOther {
                    swap(id, best.id)
                } else if let o = others[best.id] {
                    // Trade places: the spectator's track gets its own body back.
                    others[best.id]?.follow(t)
                    tracks[id]?.follow(o)
                }
            } else if doubt >= 20 {
                // Most of a second in nobody's clothes we know: let go, so a stranger doesn't play on their score.
                release(id, now: now)
            }
        }
    }

    /// Lets go of the body a player's track is on. The player counts as lost, and is looked for again.
    func release(_ id: Int, now: Double) {
        guard let t = tracks[id], t.lastFrame == frame else { return }
        var o = Track(id: nextOther, pose: t.pose, now: now, frame: frame)
        o.size = t.size
        others[nextOther] = o
        nextOther += 1
        tracks[id]?.lastFrame = frame - Self.shortGap - 1
        tracks[id]?.lastSeen = now - 1
        tracks[id]?.velocity = .zero
        tracks[id]?.doubt = 0
        if t.pose.points.count >= 5 { unassigned.append(t.pose) }
    }

    /// A lost player whose clothes show up on a body nobody is following gets that body back, after a few
    /// frames in a row. Only when it's clear: nobody else in view may look nearly as much like them.
    private func refindByClothes() {
        let lost = tracks.values.filter { frame - $0.lastFrame > 3 && !$0.looks.isEmpty }.sorted { $0.id < $1.id }
        guard !lost.isEmpty else { return }
        let bodies = others.values.filter { $0.lastFrame == frame && $0.pose.isFullEnough }
        for t in lost {
            let gap = frame - t.lastFrame
            let ranked = bodies.compactMap { o in t.likeness(o.pose).map { (body: o, like: $0) } }.sorted { $0.like > $1.like }
            tracks[t.id]?.lead = nil
            guard gap <= Self.clothesGap, let top = ranked.first else { continue }
            let second = ranked.count > 1 ? ranked[1].like : 0
            // Someone who was already standing there before the player vanished is most likely a spectator.
            let newcomer = top.body.born >= t.lastFrame - 2
            guard top.like >= (newcomer ? 0.8 : 0.88), top.like - second >= (newcomer ? 0.08 : 0.15) else { continue }
            // Two missing players dressed alike: leave it to their faces.
            guard !lost.contains(where: { $0.id != t.id && ($0.likeness(top.body.pose) ?? 0) > top.like - 0.1 }) else { continue }
            // No further away than they could have walked.
            guard distance(t.pose, top.body.pose) < t.size * (0.8 + 0.06 * CGFloat(gap)) else { continue }
            let frames = t.lead?.body == top.body.id ? (t.lead?.frames ?? 0) + 1 : 1
            if frames >= 5 {
                tracks[t.id]?.follow(top.body)
                others[top.body.id] = nil
                if gap > Self.shortGap { foundByClothes.append(t.id) }
            } else {
                tracks[t.id]?.lead = (top.body.id, frames)
            }
        }
    }

    /// Learns what people look like, but only while nobody is close enough to be mixed up with them.
    private func learnClothes(locked: Bool) {
        func learned(_ t: Track, player: Bool) -> Track {
            var t = t
            guard t.lastFrame == frame, let c = t.pose.clothes, frame - t.crowdedAt > 15, t.doubt == 0 else { return t }
            guard let i = t.looks.indices.max(by: { t.looks[$0].similarity(c) < t.looks[$1].similarity(c) }) else {
                t.looks = [c]
                return t
            }
            if t.looks[i].similarity(c) >= 0.65 {
                t.fresh = 0
                // A player's look from the lock stays as it was: it's the one we know is right.
                if !player || i > 0 { t.looks[i].learn(c, rate: 0.05) }
            } else if frame - t.crowdedAt > 90 {
                t.fresh += 1
                if t.fresh >= 20 {
                    t.fresh = 0
                    if t.looks.count >= 4 { t.looks.remove(at: 1) }
                    t.looks.append(c)
                }
            }
            return t
        }
        for (id, t) in tracks { tracks[id] = learned(t, player: locked) }
        for (id, t) in others { others[id] = learned(t, player: false) }
    }

    /// The bodies most worth a face check for these missing players: their clothes first, then the nearest.
    /// `turn` moves through the rest, so with a crowd everyone gets looked at sooner or later.
    func suspects(for missing: Set<Int>, limit: Int, turn: Int) -> [Pose] {
        guard unassigned.count > limit else { return unassigned }
        let lost = missing.compactMap { tracks[$0] }
        func worth(_ p: Pose) -> CGFloat {
            lost.map { CGFloat($0.likeness(p) ?? 0.5) - min(1, distance($0.pose, p)) * 0.3 }.max() ?? 0
        }
        let ranked = unassigned.map { (pose: $0, worth: worth($0)) }.sorted { $0.worth > $1.worth }.map(\.pose)
        let sure = limit * 2 / 3, rest = Array(ranked[sure...])
        return Array(ranked[..<sure]) + (0..<(limit - sure)).map { rest[(turn + $0) % rest.count] }
    }

    /// A clear look at a player's face proved this is their body: remember what it wears, in case the first
    /// look was spoiled (someone standing in front of them when the players were locked).
    func confirm(_ id: Int) {
        guard let t = tracks[id], t.lastFrame == frame, frame - t.crowdedAt > 15, let c = t.pose.clothes,
              (t.likeness(t.pose) ?? 0) < 0.65 else { return }
        if t.looks.count >= 4 { tracks[id]?.looks.remove(at: 1) }
        tracks[id]?.looks.append(c)
        tracks[id]?.doubt = 0
    }

    /// How alike a player's clothes and a body's are, or nil when it can't be told.
    func likeness(_ id: Int, _ p: Pose) -> Float? { tracks[id]?.likeness(p) }

    // MARK: Bookkeeping

    /// Drops tracks that haven't matched anyone for more than `maxMissed` frames.
    func prune(maxMissed: Int) {
        tracks = tracks.filter { frame - $0.value.lastFrame <= maxMissed }
    }

    func keepOnly(_ ids: Set<Int>) {
        tracks = tracks.filter { ids.contains($0.key) }
    }

    /// Two players' tracks are the wrong way round: swap what each one follows. Their clothes stay their own.
    func swap(_ a: Int, _ b: Int) {
        guard let ta = tracks[a], let tb = tracks[b] else { return }
        tracks[a]?.follow(tb)
        tracks[b]?.follow(ta)
    }

    /// Face recognition found a lost player on a body nobody is following: the track follows that body again.
    /// `near` is where the body was when its face was checked (it may have moved a little since).
    /// False if the player was found some other way meanwhile, or the body is gone.
    @discardableResult
    func attach(_ id: Int, near: CGPoint, now: Double) -> Bool {
        guard let tr = tracks[id], frame - tr.lastFrame >= 5 else { return false }
        let close = others.values.filter { $0.lastFrame == frame }.map { o in
            (o: o, d: hypot((o.pose.center.x - near.x) * aspect, o.pose.center.y - near.y))
        }.min { $0.d < $1.d }
        guard let close, close.d < 0.2 else { return false }
        tracks[id]?.follow(close.o)
        others[close.o.id] = nil
        // The face is proof, so what they wear now (a jacket off, say) counts from here on.
        if let c = close.o.pose.clothes, (tracks[id]?.likeness(close.o.pose) ?? 0) < 0.65 {
            if (tracks[id]?.looks.count ?? 0) >= 4 { tracks[id]?.looks.remove(at: 1) }
            tracks[id]?.looks.append(c)
        }
        unassigned.removeAll { $0.center == close.o.pose.center }
        return true
    }

    /// The host pointed at this player's real body on the phone: that settles it, whatever clothes and faces say.
    /// `body` is that body's track number. Whoever was on it trades places with the player.
    /// False when that body isn't in view any more.
    @discardableResult
    func place(_ id: Int, on body: Int) -> Bool {
        guard let t = tracks[id] else { return false }
        if body >= Self.firstOther {
            guard let o = others[body], frame - o.lastFrame <= 20 else { return false }
            if frame - t.lastFrame <= 20 {
                // The stranger this player was on goes on being watched.
                others[body]?.follow(t)
                others[body]?.looks = t.pose.clothes.map { [$0] } ?? []
            } else {
                others[body] = nil
            }
            tracks[id]?.follow(o)
            unassigned = others.values.filter { $0.lastFrame == frame && $0.pose.points.count >= 5 }.sorted { $0.size > $1.size }.map(\.pose)
        } else {
            guard let o = tracks[body], frame - o.lastFrame <= 20 else { return false }
            if body != id { swap(id, body) }
        }
        for i in Set([id, body]) {
            guard let now = tracks[i], frame - now.lastFrame <= 20, let c = now.pose.clothes, (now.likeness(now.pose) ?? 0) < 0.65 else { continue }
            // Their old looks were learned from the wrong person, and would pull them back there.
            tracks[i]?.looks = [c]
        }
        return true
    }

    /// Gives tracks new numbers (old → new) when the players are locked; tracks left out carry on as
    /// spectators, so they can't take over a player's place.
    func renumber(_ map: [Int: Int]) {
        var out: [Int: Track] = [:]
        for (old, t) in tracks {
            var n = Track(id: map[old] ?? nextOther, pose: t.pose, now: t.lastSeen, frame: t.lastFrame)
            n.born = t.born
            n.size = t.size
            n.velocity = t.velocity
            n.looks = t.looks
            n.crowdedAt = t.crowdedAt
            if map[old] != nil {
                out[n.id] = n
            } else {
                others[nextOther] = n
                nextOther += 1
            }
        }
        tracks = out
    }
}

/// The cheapest way to pair rows with columns (the Hungarian method). Needs at least as many columns as rows.
enum Assignment {
    static func solve(_ cost: [[Double]]) -> [Int] {
        let n = cost.count
        guard n > 0, let m = cost.first?.count, m >= n else { return [] }
        var u = [Double](repeating: 0, count: n + 1), v = [Double](repeating: 0, count: m + 1)
        var owner = [Int](repeating: 0, count: m + 1), way = [Int](repeating: 0, count: m + 1)
        for i in 1...n {
            owner[0] = i
            var j0 = 0
            var least = [Double](repeating: .infinity, count: m + 1)
            var used = [Bool](repeating: false, count: m + 1)
            repeat {
                used[j0] = true
                let i0 = owner[j0]
                var delta = Double.infinity, j1 = 0
                for j in 1...m where !used[j] {
                    let c = cost[i0 - 1][j - 1] - u[i0] - v[j]
                    if c < least[j] { least[j] = c; way[j] = j0 }
                    if least[j] < delta { delta = least[j]; j1 = j }
                }
                for j in 0...m {
                    if used[j] { u[owner[j]] += delta; v[j] -= delta } else { least[j] -= delta }
                }
                j0 = j1
            } while owner[j0] != 0
            repeat {
                let j1 = way[j0]
                owner[j0] = owner[j1]
                j0 = j1
            } while j0 != 0
        }
        var out = [Int](repeating: 0, count: n)
        for j in 1...m where owner[j] > 0 { out[owner[j] - 1] = j - 1 }
        return out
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

    /// One of the main player's hands, by their own side.
    enum Hand {
        case right, left
        var other: Hand { self == .right ? .left : .right }
    }

    /// Vision's names for a hand's wrist, elbow and shoulder. A mirrored picture swaps which side Vision calls right
    /// and left.
    static func joints(_ hand: Hand, mirrored: Bool) -> (wrist: Joint, elbow: Joint, shoulder: Joint) {
        (hand == .right) != mirrored ? (.rightWrist, .rightElbow, .rightShoulder) : (.leftWrist, .leftElbow, .leftShoulder)
    }

    /// Where a hand points (camera coordinates: a little past the wrist, toward the fingers) and where its wrist is,
    /// or nil while the hand is down. To start pointing the forearm has to be raised (wrist above the elbow), so a
    /// hand resting at someone's side never picks anything by accident. A hand that is already pointing (`keep`)
    /// may dip lower: reaching across the body to the far tiles holds the forearm level, and the pointer used to
    /// drop out there (Kelvin, 2027-01-01: "My right hand trying to select the left menu item is always losing
    /// track"). Either way the wrist has to stay above the belly.
    static func hand(_ p: Pose, _ hand: Hand, mirrored: Bool, keep: Bool) -> (point: CGPoint, wrist: CGPoint)? {
        let j = joints(hand, mirrored: mirrored)
        guard let wrist = p[j.wrist] else { return nil }
        if let s = p.shoulderMid, wrist.y > s.y + p.height * 0.22 { return nil }
        guard let elbow = p[j.elbow] else {
            // No elbow seen: the wrist counts while it is well above the hips.
            if let hip = p.hipMid, wrist.y > hip.y - p.height * 0.08 { return nil }
            return (wrist, wrist)
        }
        guard wrist.y < elbow.y + p.height * (keep ? 0.1 : 0.02) else { return nil }
        return (CGPoint(x: wrist.x + (wrist.x - elbow.x) * 0.3, y: wrist.y + (wrist.y - elbow.y) * 0.3), wrist)
    }
}
