import SwiftUI

enum ModeKind: String, CaseIterable, Identifiable {
    case boxDodge, statueTag, funnyFaces

    var id: String { rawValue }

    var title: String {
        switch self {
        case .boxDodge: return "Dodge & Grab"
        case .statueTag: return "Statue Tag"
        case .funnyFaces: return "Funny Faces"
        }
    }

    var howTo: String {
        switch self {
        case .boxDodge: return "Dodge the box buddies, grab the stars!"
        case .statueTag: return "Dance on green. FREEZE on red!"
        case .funnyFaces: return "Copy the silly face before the snap!"
        }
    }

    var scoring: String {
        switch self {
        case .boxDodge: return "Bonk −1 to −3 · Star +3 · Clean round +5"
        case .statueTag: return "Freeze +3 · Dance on green +1"
        case .funnyFaces: return "Match +5 · Nice try +1"
        }
    }

    var symbol: String {
        switch self {
        case .boxDodge: return "star.fill"
        case .statueTag: return "light.beacon.max.fill"
        case .funnyFaces: return "face.smiling.inverse"
        }
    }

    var colors: [Color] {
        switch self {
        case .boxDodge: return [Color(red: 1.0, green: 0.36, blue: 0.48), Color(red: 1.0, green: 0.6, blue: 0.15)]
        case .statueTag: return [Color(red: 0.1, green: 0.85, blue: 0.75), Color(red: 0.2, green: 0.45, blue: 1.0)]
        case .funnyFaces: return [Color(red: 1.0, green: 0.78, blue: 0.1), Color(red: 0.75, green: 0.3, blue: 1.0)]
        }
    }

    func make() -> GameMode {
        switch self {
        case .boxDodge: return BoxDodgeMode()
        case .statueTag: return StatueTagMode()
        case .funnyFaces: return FunnyFacesMode()
        }
    }
}

/// Where menu tiles sit, in normalized screen coordinates. Up to 4 in a row; more go in rows of 5.
enum MenuLayout {
    static func rect(_ i: Int, count: Int = ModeKind.allCases.count) -> CGRect {
        if count <= 4 {
            let margin: CGFloat = count > 2 ? 0.04 : 0.06, gap: CGFloat = count > 2 ? 0.025 : 0.04
            let w = (1 - 2 * margin - gap * CGFloat(count - 1)) / CGFloat(count)
            return CGRect(x: margin + CGFloat(i) * (w + gap), y: 0.28, width: w, height: 0.58)
        }
        let cols = 5, margin: CGFloat = 0.04, gap: CGFloat = 0.02
        let w = (1 - 2 * margin - gap * CGFloat(cols - 1)) / CGFloat(cols)
        let h: CGFloat = 0.345
        let row = i / cols, col = i % cols
        return CGRect(x: margin + CGFloat(col) * (w + gap), y: 0.235 + CGFloat(row) * (h + 0.03), width: w, height: h)
    }

    static func tileIndex(at p: CGPoint, count: Int = ModeKind.allCases.count) -> Int? {
        (0..<count).first { rect($0, count: count).contains(p) }
    }
}

enum RoundPhase {
    case telegraph, live, frozen
}

struct RoundContext {
    let round: Int
    let roundsInMode: Int
    let players: [Player]
    let settings: GameSettings
    var stage: BoxStage = .jellyPark

    var poses: [Pose] { players.compactMap(\.pose) }

    var avgHeight: CGFloat {
        let hs = poses.map(\.height)
        return hs.isEmpty ? 0.7 : hs.reduce(0, +) / CGFloat(hs.count)
    }

    var avgHeadY: CGFloat {
        let ys = poses.compactMap { $0.head?.y }
        return ys.isEmpty ? 0.25 : ys.reduce(0, +) / CGFloat(ys.count)
    }

    var avgFootY: CGFloat {
        let ys = poses.compactMap(\.footY)
        return ys.isEmpty ? min(0.97, avgHeadY + avgHeight * 0.88) : ys.reduce(0, +) / CGFloat(ys.count)
    }

    var avgKneeY: CGFloat {
        let ys = poses.flatMap { [$0[.leftKnee]?.y, $0[.rightKnee]?.y].compactMap { $0 } }
        return ys.isEmpty ? avgFootY - avgHeight * 0.24 : ys.reduce(0, +) / CGFloat(ys.count)
    }
}

protocol GameMode: AnyObject {
    var kind: ModeKind { get }
    var telegraphDuration: Double { get }
    var liveDuration: Double { get }
    var needsOutlines: Bool { get }
    var needsFaces: Bool { get }
    func setFaces(_ faces: [Int: VisionJobs.FaceReading])
    /// The moment (seconds from telegraph start) the snapshot froze, for early skips.
    func setFreezeTime(_ t: Double)
    func startRound(_ ctx: RoundContext)
    func tick(phase: RoundPhase, elapsed: Double, players: [Player])
    func items(phase: RoundPhase, progress: Double) -> [DrawItem]
    func judge(poses: [Int: Pose], outlines: [Int: [CGPoint]], players: [Player], settings: GameSettings) -> [Int: RoundResult]
    func banner(phase: RoundPhase) -> String
}

extension GameMode {
    var needsOutlines: Bool { false }
    var needsFaces: Bool { false }
    func setFaces(_ faces: [Int: VisionJobs.FaceReading]) {}
    func setFreezeTime(_ t: Double) {}
    func tick(phase: RoundPhase, elapsed: Double, players: [Player]) {}
}

func clamp(_ v: CGFloat, _ lo: CGFloat, _ hi: CGFloat) -> CGFloat { min(hi, max(lo, v)) }

// MARK: - Stages

enum BoxTheme: String, Codable {
    case jelly, fruit, gift, robot, monster
}

struct BoxLook {
    let theme: BoxTheme
    let variant: Int
}

enum BoxStage: Int, CaseIterable, Identifiable {
    case jellyPark, bubbleGarden, fruitStall, nightMarket, giftFactory, toyTown, robotLab, spaceStation, monsterIsland, thunderCastle

    var id: Int { rawValue }
    var number: Int { rawValue + 1 }

    var title: String {
        ["Jelly Park", "Bubble Garden", "Fruit Stall", "Night Market", "Gift Factory",
         "Toy Town", "Robot Lab", "Space Station", "Monster Island", "Thunder Castle"][rawValue]
    }

    var theme: BoxTheme { [BoxTheme.jelly, .fruit, .gift, .robot, .monster][rawValue / 2] }

    var colors: [Color] {
        let c: [(Double, Double, Double, Double, Double, Double)] = [
            (1.0, 0.55, 0.75, 0.6, 0.45, 1.0), (0.45, 0.9, 1.0, 0.35, 0.65, 1.0),
            (0.6, 0.85, 0.2, 0.95, 0.6, 0.1), (1.0, 0.55, 0.25, 0.48, 0.24, 0.72),
            (1.0, 0.35, 0.35, 0.25, 0.5, 1.0), (1.0, 0.76, 0.2, 1.0, 0.36, 0.62),
            (0.3, 0.85, 1.0, 0.25, 0.31, 0.65), (0.35, 0.25, 0.8, 0.08, 0.06, 0.25),
            (0.35, 0.85, 0.55, 0.18, 0.55, 0.35), (0.48, 0.36, 1.0, 0.17, 0.12, 0.35),
        ]
        let v = c[rawValue]
        return [Color(red: v.0, green: v.1, blue: v.2), Color(red: v.3, green: v.4, blue: v.5)]
    }

    /// Box buddies on screen in a round (0-based).
    func boxCount(round r: Int) -> Int {
        let base = [1, 1, 1, 2, 2, 2, 2, 2, 2, 3][rawValue]
        let cap = [2, 2, 3, 3, 3, 3, 4, 4, 4, 5][rawValue]
        return min(base + r / 2, cap)
    }

    /// Stars to grab from round 3 on.
    var goodies: Int { [1, 2, 2, 2, 2, 3, 3, 3, 3, 4][rawValue] }

    var speed: ClosedRange<CGFloat> {
        let lo = 0.05 + CGFloat(rawValue) * 0.009
        return lo...(lo + 0.035)
    }

    /// From stage 5, boxes bounce diagonally.
    var diagonal: Bool { rawValue >= 4 }
    /// From stage 6, stars drift too.
    var driftingStars: Bool { rawValue >= 5 }
}

// MARK: - Dodge & Grab

final class BoxDodgeMode: GameMode {
    let kind = ModeKind.boxDodge
    private(set) var telegraphDuration = 2.6
    private(set) var liveDuration = 4.0
    var needsOutlines: Bool { true }
    private(set) var stage: BoxStage = .jellyPark

    private struct MovingBox { var origin: CGRect; var vx: CGFloat; var vy: CGFloat; var look: BoxLook }
    private struct Goodie { var origin: CGPoint; var radius: CGFloat; var vx: CGFloat; var phase: Double }
    private var boxes: [MovingBox] = []
    private var goodies: [Goodie] = []
    private var collected = Set<Int>()
    private var xRange: ClosedRange<CGFloat> = 0.03...0.97
    private var yRange: ClosedRange<CGFloat> = 0.1...0.95
    private var tabletop = false
    /// When the snapshot froze; nil means the round ran to its natural end.
    private var freezeTime: Double?

    func setFreezeTime(_ t: Double) {
        freezeTime = min(max(t, 0), endTime)
    }

    func startRound(_ ctx: RoundContext) {
        stage = ctx.stage
        collected = []
        freezeTime = nil
        let r = ctx.round
        telegraphDuration = max(2.0, 2.8 - Double(r) * 0.08) + ctx.settings.tvDelay
        liveDuration = max(3.2, 4.2 - Double(r) * 0.1)
        let headY = ctx.avgHeadY, footY = ctx.avgFootY, h = ctx.avgHeight
        // Tabletop: players sit close, so only heads and shoulders show. Bigger, slower buddies
        // stay around head height, and stars float within a head-dodge's reach.
        let table = ctx.settings.tabletop
        tabletop = table
        let top: CGFloat, bottom: CGFloat
        if table {
            top = clamp(headY - 0.3, 0.03, 0.4)
            bottom = clamp(headY + 0.38, top + 0.4, 0.98)
        } else {
            top = clamp(headY - h * 0.1, 0.04, 0.6)
            bottom = clamp(ctx.settings.upperBodyOnly ? headY + h * 0.55 : footY + 0.02, top + 0.25, 0.98)
        }
        xRange = 0.03...0.97
        yRange = top...bottom
        let speedUp = (1 + CGFloat(r) * 0.04) * (table ? 0.8 : 1)
        let grow: CGFloat = table ? 1.6 : 1
        var placed: [CGRect] = []
        boxes = []
        for i in 0..<stage.boxCount(round: r) {
            let w = CGFloat.random(in: 0.09...0.13) * grow, hh = CGFloat.random(in: 0.13...0.19) * grow
            var rect = CGRect(x: 0.5, y: top, width: w, height: hh)
            for _ in 0..<12 {
                rect.origin = CGPoint(x: CGFloat.random(in: 0.03...(0.97 - w)), y: CGFloat.random(in: top...max(top, bottom - hh)))
                if !placed.contains(where: { $0.insetBy(dx: -0.05, dy: -0.05).intersects(rect) }) { break }
            }
            placed.append(rect)
            let v = CGFloat.random(in: stage.speed) * speedUp * (Bool.random() ? 1 : -1)
            let vy = stage.diagonal ? CGFloat.random(in: stage.speed) * 0.6 * (Bool.random() ? 1 : -1) : 0
            boxes.append(MovingBox(origin: rect, vx: v, vy: vy, look: BoxLook(theme: stage.theme, variant: i + Int.random(in: 0..<4))))
        }

        // Stars to grab, from round 3 on, placed where players can reach them.
        goodies = []
        if r >= 2 {
            let ps = ctx.poses
            for i in 0..<stage.goodies {
                let anchor = ps.isEmpty ? nil : ps[i % ps.count]
                let ph = table ? 0.55 : (anchor?.height ?? h)
                let cx = (table ? anchor?.head?.x : nil) ?? anchor?.center.x ?? CGFloat.random(in: 0.2...0.8)
                let cy = table ? clamp((anchor?.head?.y ?? headY) + 0.1, top + 0.1, bottom - 0.1) : (anchor?.center.y ?? (top + bottom) / 2)
                var c = CGPoint.zero
                for _ in 0..<10 {
                    let a = CGFloat.random(in: 0...(2 * .pi))
                    let d = ph * CGFloat.random(in: 0.25...0.42)
                    c = CGPoint(x: clamp(cx + cos(a) * d, 0.06, 0.94), y: clamp(cy - abs(sin(a)) * d * 1.1, top + 0.03, bottom - 0.05))
                    if !placed.contains(where: { $0.insetBy(dx: -0.04, dy: -0.04).contains(c) }) { break }
                }
                let drift = stage.driftingStars ? CGFloat.random(in: 0.015...0.03) * (Bool.random() ? 1 : -1) : 0
                goodies.append(Goodie(origin: c, radius: max(0.04, ph * 0.075), vx: drift, phase: Double.random(in: 0...6)))
            }
        }
    }

    /// Bounces a coordinate back and forth inside lo...hi.
    private func reflect(_ v: CGFloat, _ lo: CGFloat, _ hi: CGFloat) -> CGFloat {
        let span = hi - lo
        guard span > 0 else { return lo }
        var m = (v - lo).truncatingRemainder(dividingBy: 2 * span)
        if m < 0 { m += 2 * span }
        return lo + (m <= span ? m : 2 * span - m)
    }

    private func rect(_ b: MovingBox, t: Double) -> CGRect {
        let w = b.origin.width, h = b.origin.height
        let x = reflect(b.origin.minX + b.vx * CGFloat(t), xRange.lowerBound, xRange.upperBound - w)
        let y = reflect(b.origin.minY + b.vy * CGFloat(t), yRange.lowerBound, max(yRange.lowerBound, yRange.upperBound - h))
        return CGRect(x: x, y: y, width: w, height: h)
    }

    private func center(_ g: Goodie, t: Double) -> CGPoint {
        CGPoint(x: reflect(g.origin.x + g.vx * CGFloat(t), 0.06, 0.94),
                y: g.origin.y + CGFloat(sin(t * 2.2 + g.phase)) * 0.012)
    }

    private var endTime: Double { telegraphDuration + liveDuration }

    func items(phase: RoundPhase, progress: Double) -> [DrawItem] {
        let t: Double
        switch phase {
        case .telegraph: t = progress * telegraphDuration
        case .live: t = telegraphDuration + progress * liveDuration
        case .frozen: t = freezeTime ?? endTime
        }
        let solid = phase != .telegraph
        let alpha = phase == .telegraph ? 0.35 + 0.65 * progress : 1
        var out: [DrawItem] = boxes.map { .box(rect($0, t: t), solid: solid, alpha: alpha, look: $0.look) }
        for (i, g) in goodies.enumerated() {
            out.append(.goodie(center: center(g, t: t), radius: g.radius, solid: solid, collected: collected.contains(i)))
        }
        return out
    }

    func judge(poses: [Int: Pose], outlines: [Int: [CGPoint]], players: [Player], settings: GameSettings) -> [Int: RoundResult] {
        let t = freezeTime ?? endTime
        let finals = boxes.map { rect($0, t: t) }
        let stars = goodies.map { (center($0, t: t), $0.radius) }
        let parts = BodyPart.scored(upperBodyOnly: settings.upperBodyOnly || tabletop)
        var out: [Int: RoundResult] = [:]
        for p in players {
            guard let pose = poses[p.id] else {
                // Hiding at the snap breaks the clean streak instead of preserving it.
                var r = RoundResult(note: "Not seen")
                r.streakEligible = true
                out[p.id] = r
                continue
            }
            var hit = Set<BodyPart>()
            for part in parts {
                let pts = part.joints.compactMap { pose[$0] }
                if pts.contains(where: { pt in finals.contains { $0.contains(pt) } }) { hit.insert(part) }
            }
            // Outline check: a box holding 15%+ of the player's outline catches the nearest body part.
            let outline = outlines[p.id] ?? []
            if outline.count > 20 {
                for box in finals {
                    let inside = outline.filter { box.contains($0) }.count
                    if Double(inside) / Double(outline.count) >= 0.15 {
                        let candidates = parts.filter { !hit.contains($0) }.compactMap { part -> (BodyPart, CGFloat)? in
                            let ds = part.joints.compactMap { pose[$0] }.map { dist($0, box) }
                            guard let d = ds.min() else { return nil }
                            return (part, d)
                        }
                        if let nearest = candidates.min(by: { $0.1 < $1.1 }), nearest.1 < pose.height * 0.12 {
                            hit.insert(nearest.0)
                        }
                    }
                }
            }

            var r = RoundResult()
            r.streakEligible = true
            for part in hit { r.hitPoints += part.joints.compactMap { pose[$0] } }

            // Stars: any body part touching counts (joints or the body outline).
            var grabbed = 0
            for (i, s) in stars.enumerated() {
                let reach = s.1 * 1.3
                let touchJoint = pose.points.values.first { hypot($0.x - s.0.x, $0.y - s.0.y) <= reach }
                let touchOutline = outline.contains { hypot($0.x - s.0.x, $0.y - s.0.y) <= s.1 }
                if touchJoint != nil || touchOutline {
                    grabbed += 1
                    collected.insert(i)
                    r.goodPoints.append(touchJoint ?? s.0)
                }
            }

            r.delta = grabbed * 3 - hit.reduce(0) { $0 + $1.penalty }
            if hit.isEmpty {
                r.clean = true
                r.bonus = 5
                r.note = grabbed > 0 ? "Star grabbed! Clean!" : "Clean!"
            } else {
                r.note = grabbed > 0 ? "Star, but bonked!" : (hit.contains(.head) ? "Bonk on the head!" : "Bonked by a buddy!")
            }
            out[p.id] = r
        }
        return out
    }

    private func dist(_ p: CGPoint, _ r: CGRect) -> CGFloat {
        let dx = max(r.minX - p.x, 0, p.x - r.maxX)
        let dy = max(r.minY - p.y, 0, p.y - r.maxY)
        return hypot(dx, dy)
    }

    func banner(phase: RoundPhase) -> String {
        switch phase {
        case .telegraph: return goodies.isEmpty ? "Watch them move..." : "Spot the stars..."
        case .live: return goodies.isEmpty ? "DODGE!" : "DODGE & GRAB!"
        case .frozen: return "SNAP!"
        }
    }
}

// MARK: - Statue Tag

final class StatueTagMode: GameMode {
    let kind = ModeKind.statueTag
    private(set) var telegraphDuration = 3.5
    private(set) var liveDuration = 2.5

    private var grace = 0.6
    private var greenStart: [Int: Pose] = [:]
    private var danced: [Int: CGFloat] = [:]
    private var baseline: [Int: Pose] = [:]
    private var moved: [Int: [CGPoint]] = [:]
    private var maxMotion: [Int: CGFloat] = [:]
    private let freezeLimit: CGFloat = 0.06
    private let danceNeeded: CGFloat = 0.12
    private var tabletop = false

    func startRound(_ ctx: RoundContext) {
        telegraphDuration = Double.random(in: 3.0...5.0) + ctx.settings.tvDelay
        liveDuration = min(4.0, 2.2 + Double(ctx.round) * 0.3)
        grace = 0.5 + ctx.settings.tvDelay
        tabletop = ctx.settings.tabletop
        greenStart = [:]
        danced = [:]
        baseline = [:]
        moved = [:]
        maxMotion = [:]
    }

    private func motion(_ a: Pose, _ b: Pose) -> (CGFloat, [CGPoint]) {
        var sum: CGFloat = 0, n: CGFloat = 0
        var movers: [CGPoint] = []
        for (j, pt) in a.points {
            guard let q = b[j] else { continue }
            let d = hypot(pt.x - q.x, pt.y - q.y) / max(a.height, 0.05)
            sum += d
            n += 1
            if d > freezeLimit * 1.6 { movers.append(pt) }
        }
        return (n >= 4 ? sum / n : 0, movers)
    }

    func tick(phase: RoundPhase, elapsed: Double, players: [Player]) {
        for p in players {
            guard let pose = p.pose else { continue }
            switch phase {
            case .telegraph:
                // Green light: reward dancing (how far joints travel from where they started).
                if let start = greenStart[p.id] {
                    danced[p.id] = max(danced[p.id] ?? 0, motion(pose, start).0)
                } else {
                    greenStart[p.id] = pose
                }
            case .live:
                guard elapsed >= grace else { continue }
                guard let base = baseline[p.id] else {
                    baseline[p.id] = pose
                    continue
                }
                let (m, movers) = motion(pose, base)
                if m > (maxMotion[p.id] ?? 0) {
                    maxMotion[p.id] = m
                    moved[p.id] = movers
                }
            case .frozen:
                break
            }
        }
    }

    func items(phase: RoundPhase, progress: Double) -> [DrawItem] {
        [.light(green: phase == .telegraph)]
    }

    func judge(poses: [Int: Pose], outlines: [Int: [CGPoint]], players: [Player], settings: GameSettings) -> [Int: RoundResult] {
        var out: [Int: RoundResult] = [:]
        for p in players {
            var r = RoundResult()
            let didDance = (danced[p.id] ?? 0) >= danceNeeded
            if baseline[p.id] == nil || poses[p.id] == nil {
                // Stepping out of frame during the freeze earns nothing.
                r.note = "Not seen"
            } else if (maxMotion[p.id] ?? 0) > freezeLimit {
                r.hitPoints = moved[p.id] ?? []
                if r.hitPoints.isEmpty, let pose = poses[p.id] { r.hitPoints = Array(pose.points.values) }
                r.delta = didDance ? 1 : 0
                r.note = "Wobbly!"
            } else {
                r.delta = 3 + (didDance ? 1 : 0)
                r.goodPoints = poses[p.id].map { Array($0.points.values) } ?? []
                r.note = didDance ? "Great dance, perfect statue!" : "Perfect statue!"
                r.clean = true
            }
            out[p.id] = r
        }
        return out
    }

    func banner(phase: RoundPhase) -> String {
        switch phase {
        case .telegraph: return tabletop ? "GREEN LIGHT! Wiggle!" : "GREEN LIGHT! Dance!"
        case .live: return "FREEZE!"
        case .frozen: return "SNAP!"
        }
    }
}

// MARK: - Funny Faces

/// A face to copy. Checked from face landmarks at the snapshot, so it works best close up (tabletop).
enum FaceGoal: Int, CaseIterable {
    case bigO, sleepy, wink, tilt, peek, cheeky

    var title: String {
        switch self {
        case .bigO: return "Big O mouth!"
        case .sleepy: return "Sleepy eyes!"
        case .wink: return "Wink!"
        case .tilt: return "Tilt your head!"
        case .peek: return "Look to the side!"
        case .cheeky: return "Wink + big O!"
        }
    }

    func matches(_ f: VisionJobs.FaceReading) -> Bool {
        let mouthOpen = f.mouthOpen > 0.09
        let closedA = f.eyeA < 0.17, closedB = f.eyeB < 0.17
        let openA = f.eyeA > 0.22, openB = f.eyeB > 0.22
        let wink = (closedA && openB) || (closedB && openA)
        switch self {
        case .bigO: return mouthOpen
        case .sleepy: return closedA && closedB
        case .wink: return wink
        case .tilt: return abs(f.roll) > 0.26
        case .peek: return abs(f.yaw) > 0.3
        case .cheeky: return wink && mouthOpen
        }
    }
}

final class FunnyFacesMode: GameMode {
    let kind = ModeKind.funnyFaces
    private(set) var telegraphDuration = 3.0
    private(set) var liveDuration = 2.0
    private var goal: FaceGoal = .bigO
    private var lastGoal: FaceGoal?
    private var faces: [Int: VisionJobs.FaceReading] = [:]

    var needsFaces: Bool { true }

    func startRound(_ ctx: RoundContext) {
        // Easy faces first; the combo face only from round 4.
        let pool = FaceGoal.allCases.filter { $0 != lastGoal && ($0 != .cheeky || ctx.round >= 3) }
        goal = pool.randomElement() ?? .bigO
        lastGoal = goal
        telegraphDuration = 2.6 + ctx.settings.tvDelay
        liveDuration = max(1.4, 2.2 - Double(ctx.round) * 0.1)
        faces = [:]
    }

    func setFaces(_ faces: [Int: VisionJobs.FaceReading]) { self.faces = faces }

    func items(phase: RoundPhase, progress: Double) -> [DrawItem] {
        [.facePrompt(goal.rawValue, live: phase != .telegraph)]
    }

    func judge(poses: [Int: Pose], outlines: [Int: [CGPoint]], players: [Player], settings: GameSettings) -> [Int: RoundResult] {
        var out: [Int: RoundResult] = [:]
        for p in players {
            var r = RoundResult()
            guard let f = faces[p.id] else {
                r.note = poses[p.id] == nil ? "Not seen" : "Face hidden!"
                out[p.id] = r
                continue
            }
            if goal.matches(f) {
                r.delta = 5
                r.clean = true
                r.streakEligible = true
                r.goodPoints = [f.center]
                r.note = ["Nailed it!", "So silly!", "Perfect copy!"].randomElement()!
            } else {
                r.delta = 1
                r.streakEligible = true
                r.note = "Nice try!"
            }
            out[p.id] = r
        }
        return out
    }

    func banner(phase: RoundPhase) -> String {
        switch phase {
        case .telegraph: return "Get ready..."
        case .live: return "MAKE THE FACE!"
        case .frozen: return "SNAP!"
        }
    }
}
