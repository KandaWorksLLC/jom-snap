import SwiftUI

// The games added in v1.7. Every mode uses the same engine: shapes on screen, body tracking,
// a snapshot, and scoring by body part. Positions are normalized to the camera image (0...1);
// sizes are in camera-height units, with `aspect` (width / height) used to keep circles round.
//
// Since 1.12 every game has 10 stages (`RoundContext.level`, see Stages.swift) that get harder one by one,
// and every game scores a round from 0 to 10 (Kelvin, 2026-12-11).

// MARK: - Shared helpers

/// Distance between two normalized points, in camera-height units.
func hdist(_ p: CGPoint, _ q: CGPoint, _ aspect: CGFloat) -> CGFloat {
    hypot((p.x - q.x) * aspect, p.y - q.y)
}

/// Bounces a value back and forth inside lo...hi.
func bounce(_ v: CGFloat, _ lo: CGFloat, _ hi: CGFloat) -> CGFloat {
    let span = hi - lo
    guard span > 0 else { return lo }
    var m = (v - lo).truncatingRemainder(dividingBy: 2 * span)
    if m < 0 { m += 2 * span }
    return lo + (m <= span ? m : 2 * span - m)
}

/// 0 to 1 with a gentle start and finish.
func smooth(_ t: Double) -> Double {
    let x = min(1, max(0, t))
    return x * x * (3 - 2 * x)
}

extension Seg {
    /// The same capsule, moved sideways by `dx` (normalized x).
    func moved(_ dx: CGFloat) -> Seg {
        Seg(a: CGPoint(x: a.x + dx, y: a.y), b: CGPoint(x: b.x + dx, y: b.y), r: r)
    }
}

enum Judge {
    /// Body parts with at least one joint passing `test`.
    static func partsHit(_ pose: Pose, parts: [BodyPart], test: (CGPoint) -> Bool) -> Set<BodyPart> {
        var hit = Set<BodyPart>()
        for part in parts where part.joints.compactMap({ pose[$0] }).contains(where: test) { hit.insert(part) }
        return hit
    }

    static func points(_ hit: Set<BodyPart>, _ pose: Pose) -> [CGPoint] {
        hit.flatMap { $0.joints.compactMap { pose[$0] } }
    }

    /// Body height in camera-height units, from shoulder width (works close up, where feet are out of frame).
    static func bodyHeight(_ pose: Pose, aspect: CGFloat, fallback: CGFloat) -> CGFloat {
        guard let l = pose[.leftShoulder], let r = pose[.rightShoulder] else { return fallback }
        return clamp(hdist(l, r, aspect) * 4.2, 0.25, 1.6)
    }

    /// Points for staying clear, out of `total`, the same way in every game: a touch on the head loses them
    /// all, on the body half, and on each arm or leg 30% (Dodge & Grab, Laser Grid, Boss Battle).
    static func dodgePoints(_ hit: Set<BodyPart>, outOf total: Int) -> Int {
        if hit.isEmpty { return total }
        if hit.contains(.head) { return 0 }
        var lost: CGFloat = 0
        if !hit.isDisjoint(with: [BodyPart.neck, .leftShoulder, .rightShoulder, .leftHip, .rightHip]) { lost += 0.5 }
        let limbs: [[BodyPart]] = [[.leftElbow, .leftWrist], [.rightElbow, .rightWrist], [.leftKnee, .leftAnkle], [.rightKnee, .rightAnkle]]
        for limb in limbs where !hit.isDisjoint(with: limb) { lost += 0.3 }
        return Int((CGFloat(total) * (1 - min(1, lost))).rounded())
    }

    /// A share (0...1) of `total` points, rounded.
    static func scaled(_ share: CGFloat, outOf total: Int) -> Int {
        Int((CGFloat(total) * clamp(share, 0, 1)).rounded())
    }

    /// A round's points stay inside 0...10 in every game.
    static func capped(_ v: Int) -> Int { min(10, max(0, v)) }

    // MARK: Points screen lines

    /// What touched a player, for the points screen: "Bunny bonked your arm".
    struct Toucher {
        let name: String
        let verb: String
        var art: String?
        var symbol: String?
    }

    /// The body the way a dodge counts it: the head loses everything, the body half, each arm or leg 30%.
    enum Area: CaseIterable {
        case head, body, leftArm, rightArm, leftLeg, rightLeg

        var parts: [BodyPart] {
            switch self {
            case .head: return [.head]
            case .body: return [.neck, .leftShoulder, .rightShoulder, .leftHip, .rightHip]
            case .leftArm: return [.leftElbow, .leftWrist]
            case .rightArm: return [.rightElbow, .rightWrist]
            case .leftLeg: return [.leftKnee, .leftAnkle]
            case .rightLeg: return [.rightKnee, .rightAnkle]
            }
        }

        /// Plain words: players don't care which arm.
        var name: String {
            switch self {
            case .head: return "head"
            case .body: return "body"
            case .leftArm, .rightArm: return "arm"
            case .leftLeg, .rightLeg: return "leg"
            }
        }

        var share: CGFloat {
            switch self {
            case .head: return 1
            case .body: return 0.5
            default: return 0.3
            }
        }

        static func of(_ part: BodyPart) -> Area { allCases.first { $0.parts.contains(part) } ?? .body }
    }

    /// A dodge round line by line: the dodge's full points, then what each touch took off, adding up to
    /// `dodgePoints(hit, outOf: total)`. `touched` holds each body part touched and what touched it.
    static func dodgeLines(_ touched: [BodyPart: Toucher], outOf total: Int, clean: String = "Clean dodge",
                           base: String = "Dodge") -> [ScoreLine] {
        let hit = Set(touched.keys)
        let lost = total - dodgePoints(hit, outOf: total)
        var lines = [ScoreLine(hit.isEmpty ? clean : base, total, symbol: "checkmark.circle.fill")]
        guard lost > 0 else { return lines }
        var areas: [(Area, Toucher)] = []
        for a in Area.allCases {
            if let t = a.parts.lazy.compactMap({ touched[$0] }).first { areas.append((a, t)) }
        }
        // A touch on the head takes everything, so it's the only line.
        if let head = areas.first(where: { $0.0 == .head }) { areas = [head] }
        let shares = spread(lost, weights: areas.map { $0.0.share })
        for (k, (a, t)) in areas.enumerated() where shares[k] > 0 {
            lines.append(ScoreLine("\(t.name) \(t.verb) your \(a.name)", -shares[k], art: t.art, symbol: t.symbol))
        }
        return lines
    }

    /// Lines for touches that cost a share each (Hole in the Wall: each body part out of the hole), adding up
    /// to `lost`.
    static func touchLines(_ parts: [BodyPart], lost: Int, by t: Toucher) -> [ScoreLine] {
        guard lost > 0, !parts.isEmpty else { return [] }
        var areas: [Area] = []
        var counts: [CGFloat] = []
        for part in parts {
            let a = Area.of(part)
            if let i = areas.firstIndex(where: { $0.name == a.name }) { counts[i] += 1 } else { areas.append(a); counts.append(1) }
        }
        let shares = spread(lost, weights: counts)
        return areas.indices.filter { shares[$0] > 0 }.map { i in
            ScoreLine("\(t.name) \(t.verb) your \(areas[i].name)", -shares[i], art: t.art, symbol: t.symbol)
        }
    }

    /// Splits `total` into whole numbers in proportion to `weights` (largest remainder), adding up exactly.
    static func spread(_ total: Int, weights: [CGFloat]) -> [Int] {
        let sum = weights.reduce(0, +)
        guard total > 0, sum > 0 else { return weights.map { _ in 0 } }
        let raw = weights.map { CGFloat(total) * $0 / sum }
        var out = raw.map { Int($0.rounded(.down)) }
        var left = total - out.reduce(0, +)
        let order = raw.indices.sorted { raw[$0] - CGFloat(out[$0]) > raw[$1] - CGFloat(out[$1]) }
        for i in order where left > 0 {
            out[i] += 1
            left -= 1
        }
        return out
    }

    /// "2 stars", "Star": a count in words for the points screen.
    static func count(_ n: Int, _ one: String, _ many: String? = nil) -> String {
        n == 1 ? one : "\(n) \(many ?? one.lowercased() + "s")"
    }
}

/// Names for the game's pictures, for the points screen ("Bunny bonked your arm").
enum ArtName {
    private static let names: [String: String] = [
        "SpaceUfoA": "UFO", "SpaceUfoB": "UFO", "SpaceUfoC": "UFO", "SpaceUfoD": "UFO", "SpaceAstro": "Astronaut",
        "GiftCubeA": "Present", "GiftCubeB": "Present", "GiftRectA": "Present", "GiftRectB": "Present",
        "GiftRoundA": "Present", "GiftRoundB": "Present", "SpookyKeeper": "Gravekeeper", "SpookyPumpkinTall": "Pumpkin",
        "ItemCrateStrong": "Crate", "ItemSpikes": "Spiky saw", "PetPolar": "Polar bear", "IceBlock": "Ice block",
    ]

    /// "PetBunny" is "Bunny", "FoodWatermelon" is "Watermelon".
    static func of(_ art: String) -> String {
        if let n = names[art] { return n }
        var name = art
        for prefix in ["Pet", "Food", "Gift", "Space", "Spooky", "Item", "Watcher"] where name.hasPrefix(prefix) {
            name = String(name.dropFirst(prefix.count))
            break
        }
        // Split "IceBlock" into "Ice block".
        var out = ""
        for (i, c) in name.enumerated() {
            if i > 0 && c.isUppercase { out += " " + c.lowercased() } else { out.append(c) }
        }
        return out.isEmpty ? art : out
    }
}

extension RoundContext {
    /// Top and bottom of the area where players' bodies are (normalized y).
    var playArea: (top: CGFloat, bottom: CGFloat) {
        let top = clamp(avgHeadY - 0.14 * hf, 0.04, 0.6)
        let bottom = upperBody ? clamp(avgHeadY + 0.5 * hf, top + 0.25, 0.98) : clamp(avgFootY + 0.02, top + 0.3, 0.98)
        return (top, bottom)
    }

    /// Who reads the TV a moment late: tabletop play has no TV, so no delay.
    var seenDelay: Double { settings.tabletop ? 0 : settings.tvDelay }
}

// MARK: - Comparing poses (Mirror Me, Statue Tag's poses)

/// Compares poses by the angles of the arms and legs, so body size and where someone stands don't matter.
enum PoseMatch {
    static let limbs: [(Joint, Joint)] = [
        (.leftShoulder, .leftElbow), (.leftElbow, .leftWrist), (.rightShoulder, .rightElbow), (.rightElbow, .rightWrist),
        (.leftHip, .leftKnee), (.leftKnee, .leftAnkle), (.rightHip, .rightKnee), (.rightKnee, .rightAnkle),
    ]

    /// A pose's points in camera-height units (x stretched by the aspect), so its angles are true.
    static func hu(_ pose: Pose, aspect: CGFloat) -> [Joint: CGPoint] {
        var out: [Joint: CGPoint] = [:]
        for (j, p) in pose.points { out[j] = CGPoint(x: p.x * aspect, y: p.y) }
        return out
    }

    static func swapSide(_ j: Joint) -> Joint {
        let s = j.rawValue
        if s.hasPrefix("left") { return Joint(rawValue: "right" + s.dropFirst(4)) ?? j }
        if s.hasPrefix("right") { return Joint(rawValue: "left" + s.dropFirst(5)) ?? j }
        return j
    }

    /// 0...1: how closely the limb angles of `b` (a player) match `a` (the pose to copy), also trying the mirror
    /// image. `off` lists the player's joints that are clearly wrong. Nil when too little is visible.
    static func similarity(_ a: [Joint: CGPoint], _ b: [Joint: CGPoint], upper: Bool) -> (score: CGFloat, off: [Joint])? {
        func angle(_ p: [Joint: CGPoint], _ j1: Joint, _ j2: Joint, flip: Bool) -> CGFloat? {
            guard let a = p[j1], let b = p[j2] else { return nil }
            return atan2(b.y - a.y, (b.x - a.x) * (flip ? -1 : 1))
        }
        let used = upper ? Array(limbs.prefix(4)) : limbs
        var best: (CGFloat, [Joint])?
        for flip in [false, true] {
            var diffs: [CGFloat] = [], off: [Joint] = []
            for (j1, j2) in used {
                let b1 = flip ? swapSide(j1) : j1, b2 = flip ? swapSide(j2) : j2
                guard let x = angle(a, j1, j2, flip: false), let y = angle(b, b1, b2, flip: flip) else { continue }
                var d = abs(x - y)
                if d > .pi { d = 2 * .pi - d }
                diffs.append(d)
                if d > .pi / 5 { off.append(b2) }
            }
            guard diffs.count >= 2 else { continue }
            let score = max(0, 1 - (diffs.reduce(0, +) / CGFloat(diffs.count)) / (.pi / 2))
            if best == nil || score > best!.0 { best = (score, off) }
        }
        return best.map { (score: $0.0, off: $0.1) }
    }

    /// Fits points into a unit square, centered, keeping their shape (for the pose cards).
    static func fit(_ pts: [Joint: CGPoint]) -> [Joint: CGPoint] {
        let xs = pts.values.map(\.x), ys = pts.values.map(\.y)
        guard let minX = xs.min(), let maxX = xs.max(), let minY = ys.min(), let maxY = ys.max() else { return [:] }
        let w = maxX - minX, h = maxY - minY, s = max(w, h, 0.001)
        var out: [Joint: CGPoint] = [:]
        for (j, p) in pts {
            out[j] = CGPoint(x: (p.x - minX) / s + (s - w) / (2 * s), y: (p.y - minY) / s + (s - h) / (2 * s))
        }
        return out
    }
}

// MARK: - Pose templates (Hole in the Wall cut-outs, Mirror Me's Jom Bot, Statue Tag's poses)

struct PoseTemplate {
    let name: String
    /// Uses the legs, so it is skipped in tabletop and upper-body play.
    let fullBody: Bool
    /// 0 = easiest. Harder shapes unlock every two stages (see `pick`).
    let tier: Int
    /// Joint offsets from the neck, in body heights (x to the right of the screen, y down).
    let points: [Joint: CGPoint]

    private static let base: [Joint: CGPoint] = [
        .nose: CGPoint(x: 0, y: -0.1), .neck: .zero,
        .leftShoulder: CGPoint(x: -0.11, y: 0.02), .rightShoulder: CGPoint(x: 0.11, y: 0.02),
        .root: CGPoint(x: 0, y: 0.36), .leftHip: CGPoint(x: -0.07, y: 0.36), .rightHip: CGPoint(x: 0.07, y: 0.36),
        .leftKnee: CGPoint(x: -0.08, y: 0.62), .rightKnee: CGPoint(x: 0.08, y: 0.62),
        .leftAnkle: CGPoint(x: -0.09, y: 0.88), .rightAnkle: CGPoint(x: 0.09, y: 0.88),
    ]

    private static func make(_ name: String, tier: Int, le: (CGFloat, CGFloat), lw: (CGFloat, CGFloat),
                             re: (CGFloat, CGFloat)? = nil, rw: (CGFloat, CGFloat)? = nil,
                             legs: [Joint: CGPoint] = [:]) -> PoseTemplate {
        var p = base
        p[.leftElbow] = CGPoint(x: le.0, y: le.1)
        p[.leftWrist] = CGPoint(x: lw.0, y: lw.1)
        p[.rightElbow] = re.map { CGPoint(x: $0.0, y: $0.1) } ?? CGPoint(x: -le.0, y: le.1)
        p[.rightWrist] = rw.map { CGPoint(x: $0.0, y: $0.1) } ?? CGPoint(x: -lw.0, y: lw.1)
        for (j, v) in legs { p[j] = v }
        return PoseTemplate(name: name, fullBody: !legs.isEmpty, tier: tier, points: p)
    }

    static let all: [PoseTemplate] = [
        make("Soldier", tier: 0, le: (-0.13, 0.18), lw: (-0.14, 0.33)),
        make("Y", tier: 0, le: (-0.17, -0.12), lw: (-0.24, -0.27)),
        make("T", tier: 0, le: (-0.26, 0.02), lw: (-0.41, 0.02)),
        make("Muscles", tier: 1, le: (-0.26, 0.03), lw: (-0.25, -0.14)),
        make("Wave", tier: 1, le: (-0.14, -0.13), lw: (-0.16, -0.29), re: (0.13, 0.18), rw: (0.14, 0.33)),
        make("Airplane", tier: 1, le: (-0.25, -0.06), lw: (-0.38, -0.14), re: (0.25, 0.1), rw: (0.38, 0.18)),
        make("Teapot", tier: 2, le: (-0.22, 0.2), lw: (-0.1, 0.34), re: (0.24, -0.02), rw: (0.36, -0.14)),
        make("Superhero", tier: 2, le: (-0.12, -0.15), lw: (-0.13, -0.31), re: (0.22, 0.2), rw: (0.1, 0.34)),
        make("Robot", tier: 2, le: (-0.26, 0.03), lw: (-0.25, -0.14), re: (0.26, 0.03), rw: (0.27, 0.2)),
        make("Star", tier: 2, le: (-0.17, -0.12), lw: (-0.24, -0.27),
             legs: [.leftKnee: CGPoint(x: -0.15, y: 0.6), .rightKnee: CGPoint(x: 0.15, y: 0.6),
                    .leftAnkle: CGPoint(x: -0.25, y: 0.85), .rightAnkle: CGPoint(x: 0.25, y: 0.85)]),
        make("Disco", tier: 3, le: (-0.17, -0.12), lw: (-0.24, -0.27), re: (0.2, 0.16), rw: (0.3, 0.29)),
        make("Flamingo", tier: 3, le: (-0.26, 0.02), lw: (-0.41, 0.02),
             legs: [.leftKnee: CGPoint(x: -0.12, y: 0.5), .leftAnkle: CGPoint(x: -0.03, y: 0.66)]),
        make("Kick", tier: 3, le: (-0.24, 0.08), lw: (-0.37, 0.12), re: (0.2, -0.08), rw: (0.3, -0.2),
             legs: [.rightKnee: CGPoint(x: 0.2, y: 0.55), .rightAnkle: CGPoint(x: 0.36, y: 0.66)]),
    ]

    /// A shape for a stage: the three easiest on the first two stages, a harder group unlocking every two
    /// stages, and the easiest group dropping out from stage 8.
    static func pick(upperBody: Bool, level: Int, avoid: String?) -> PoseTemplate {
        let top = min(3, level / 2)
        let low = level >= 7 ? 1 : 0
        let fits = all.filter { (!upperBody || !$0.fullBody) && $0.name != avoid }
        let pool = fits.filter { $0.tier <= top && $0.tier >= low }
        return pool.randomElement() ?? fits.randomElement() ?? all[0]
    }
}

// MARK: - Hole in the Wall

final class HoleInWallMode: GameMode {
    let kind = ModeKind.holeInWall
    private(set) var telegraphDuration = 3.0
    private(set) var liveDuration = 3.0

    private struct Hole { let playerID: Int; let neck: CGPoint; let segs: [Seg] }
    private var holes: [Hole] = []
    private var template = PoseTemplate.all[0]
    private var aspect: CGFloat = 16.0 / 9.0
    private var upper = false
    /// How much bigger than the drawn hole a joint may be and still fit: tighter stage by stage.
    private var tolerance: CGFloat = 1.3
    /// From stage 5 the holes slide sideways as the wall comes in: how far (normalized x) by the snapshot.
    private var slide: CGFloat = 0
    private var look = 0
    private var visible = CGRect(x: 0, y: 0, width: 1, height: 1)
    /// When the snapshot was taken, seconds after the telegraph started (the planned end unless skipped).
    private var freezeAt: Double = .infinity

    func startRound(_ ctx: RoundContext) {
        aspect = ctx.aspect
        upper = ctx.upperBody
        visible = ctx.visibleRect
        look = ctx.level / 2
        let i = Double(ctx.level), r = Double(ctx.round)
        template = PoseTemplate.pick(upperBody: upper, level: ctx.level, avoid: template.name)
        telegraphDuration = max(1.8, 3.2 - 0.09 * i - 0.08 * r) + ctx.settings.tvDelay
        liveDuration = max(1.8, 3.2 - 0.1 * i - 0.06 * r)
        freezeAt = telegraphDuration + liveDuration
        tolerance = 1.3 - 0.035 * CGFloat(ctx.level)
        holes = []
        // One hole per player (Kelvin, 2026-12-11), in front of where each one stands and sized to them. Someone
        // the camera can't see this moment still gets a hole, in a free spot, and holes that would run into one
        // big hole are moved apart, so every player can see their own (it's outlined in their color).
        var spots: [(id: Int, neck: CGPoint, h: CGFloat)] = []
        for p in ctx.players {
            guard let pose = p.pose else { continue }
            spots.append((p.id, pose[.neck] ?? pose.shoulderMid ?? pose.center, Judge.bodyHeight(pose, aspect: aspect, fallback: ctx.unit)))
        }
        let neckY: CGFloat = spots.isEmpty ? 0.3 : spots.map { $0.neck.y }.reduce(0, +) / CGFloat(spots.count)
        for p in ctx.players where p.pose == nil {
            let xs = spots.map { $0.neck.x }
            let free = stride(from: CGFloat(0.15), through: 0.85, by: 0.05).max { a, b in
                (xs.map { abs($0 - a) }.min() ?? 1) < (xs.map { abs($0 - b) }.min() ?? 1)
            } ?? 0.5
            spots.append((p.id, visible.holding(CGPoint(x: free, y: neckY)), ctx.unit))
        }
        if spots.isEmpty { spots = [(-1, CGPoint(x: 0.5, y: 0.3), ctx.unit)] }
        spots = Self.apart(spots, aspect: aspect, wide: template.points.values.map { abs($0.x) }.max() ?? 0.3,
                           visible: visible)
        holes = spots.map { Hole(playerID: $0.id, neck: $0.neck, segs: segs(neck: $0.neck, h: $0.h)) }
        // Sliding holes: a small step on stages 5 and 6, a big one from stage 7, a little more each round.
        slide = 0
        if ctx.level >= 4 {
            let step = ctx.unit * ((ctx.level >= 6 ? 0.34 : 0.22) + 0.015 * CGFloat(r)) / max(0.2, aspect)
            let xs = holes.map(\.neck.x)
            let fitsRight = (xs.max() ?? 0.5) + step <= min(0.9, visible.maxX)
            let fitsLeft = (xs.min() ?? 0.5) - step >= max(0.1, visible.minX)
            let dir: CGFloat = fitsRight && fitsLeft ? (Bool.random() ? 1 : -1) : (fitsRight ? 1 : -1)
            // No room either way on the visible part: the holes stay put rather than slide into the crop.
            slide = (fitsRight || fitsLeft) ? step * dir : 0
        }
    }

    /// Moves holes sideways, as little as possible, so that neighbors don't overlap into one big hole: each is
    /// about `wide` body heights to either side of its neck (plus the limb's thickness). Kept inside the screen.
    private static func apart(_ spots: [(id: Int, neck: CGPoint, h: CGFloat)], aspect: CGFloat, wide: CGFloat,
                              visible: CGRect) -> [(id: Int, neck: CGPoint, h: CGFloat)] {
        guard spots.count > 1 else { return spots }
        var list = spots.sorted { $0.neck.x < $1.neck.x }
        func half(_ i: Int) -> CGFloat { (wide + 0.07) * list[i].h / max(0.2, aspect) }
        for _ in 0..<12 {
            var moved = false
            for i in 1..<list.count {
                let gap = (half(i - 1) + half(i)) * 0.85
                let d = list[i].neck.x - list[i - 1].neck.x
                if d < gap {
                    let push = (gap - d) / 2
                    list[i - 1].neck.x -= push
                    list[i].neck.x += push
                    moved = true
                }
            }
            // Back inside the part of the screen players can see, keeping the order.
            for i in list.indices {
                let m = min(0.45, half(i))
                let lo = max(m, visible.minX), hi = min(1 - m, visible.maxX)
                list[i].neck.x = hi >= lo ? clamp(list[i].neck.x, lo, hi) : clamp(list[i].neck.x, visible.minX, visible.maxX)
            }
            if !moved { break }
        }
        return list
    }

    /// The cut-out: thick capsules along the template's bones, a round head and a wide torso.
    private func segs(neck: CGPoint, h: CGFloat) -> [Seg] {
        func pt(_ j: Joint) -> CGPoint? {
            guard let o = template.points[j] else { return nil }
            return CGPoint(x: neck.x + o.x * h / aspect, y: neck.y + o.y * h)
        }
        var out: [Seg] = []
        if let n = pt(.nose) { out.append(Seg(a: n, b: n, r: h * 0.095)) }
        if let a = pt(.neck), let b = pt(.root) { out.append(Seg(a: a, b: b, r: h * 0.12)) }
        let limbs: [(Joint, Joint, CGFloat)] = [
            (.neck, .leftShoulder, 0.07), (.neck, .rightShoulder, 0.07),
            (.leftShoulder, .leftElbow, 0.06), (.leftElbow, .leftWrist, 0.06),
            (.rightShoulder, .rightElbow, 0.06), (.rightElbow, .rightWrist, 0.06),
            (.root, .leftHip, 0.07), (.root, .rightHip, 0.07),
            (.leftHip, .leftKnee, 0.065), (.leftKnee, .leftAnkle, 0.06),
            (.rightHip, .rightKnee, 0.065), (.rightKnee, .rightAnkle, 0.06),
        ]
        for (a, b, r) in limbs {
            if upper && (a.isLeg || b.isLeg) { continue }
            if let pa = pt(a), let pb = pt(b) { out.append(Seg(a: pa, b: pb, r: h * r)) }
        }
        return out
    }

    func setFreeze(at secondsIntoRound: Double) { freezeAt = secondsIntoRound }

    /// How far through the live part the snapshot was (1 at the planned end, less if skipped early).
    private var freezeProgress: Double {
        guard liveDuration > 0 else { return 1 }
        return min(1, max(0, (min(freezeAt, telegraphDuration + liveDuration) - telegraphDuration) / liveDuration))
    }

    /// How far the holes had slid in the snapshot photo.
    private var freezeShift: CGFloat { slide * CGFloat(smooth(freezeProgress / 0.7)) }

    /// The holes slide during the first 70% of the live part, then hold still so players can settle in.
    private func shift(_ phase: RoundPhase, _ progress: Double) -> CGFloat {
        switch phase {
        case .telegraph: return 0
        case .live: return slide * CGFloat(smooth(progress / 0.7))
        case .frozen: return freezeShift
        }
    }

    func items(phase: RoundPhase, progress: Double) -> [DrawItem] {
        let dx = shift(phase, progress)
        let all = holes.map { $0.segs.map { $0.moved(dx) } }
        let owners = holes.map(\.playerID)
        switch phase {
        case .telegraph: return [.wall(holes: all, owners: owners, approach: 0, solid: false, look: look)]
        case .live: return [.wall(holes: all, owners: owners, approach: progress, solid: true, look: look)]
        case .frozen: return [.wall(holes: all, owners: owners, approach: 1, solid: true, look: look)]
        }
    }

    func judge(poses: [Int: Pose], outlines: [Int: [CGPoint]], players: [Player], settings: GameSettings) -> [Int: RoundResult] {
        let parts = BodyPart.scored(upperBodyOnly: upper)
        var out: [Int: RoundResult] = [:]
        for p in players {
            guard let pose = poses[p.id] else {
                out[p.id] = RoundResult.notSeen
                continue
            }
            // Your own hole if you have one, otherwise the nearest.
            let neck = pose[.neck] ?? pose.center
            func at(_ h: Hole) -> CGPoint { CGPoint(x: h.neck.x + freezeShift, y: h.neck.y) }
            let own = holes.first(where: { $0.playerID == p.id })
            let hole = own ?? holes.min(by: { hdist(at($0), neck, aspect) < hdist(at($1), neck, aspect) })
            let segs = (hole?.segs ?? []).map { $0.moved(freezeShift) }
            var r = RoundResult()
            r.streakEligible = true
            var inside = 0, counted = 0
            var bumped: [BodyPart] = []
            for part in parts {
                let pts = part.joints.compactMap { pose[$0] }
                guard !pts.isEmpty else { continue }  // Hidden points are not scored.
                counted += 1
                let fits = pts.allSatisfy { pt in segs.contains { $0.contains(pt, aspect: aspect, tolerance: tolerance) } }
                if fits {
                    inside += 1
                    r.goodPoints += pts
                } else {
                    r.hitPoints += pts
                    bumped.append(part)
                }
            }
            // Every body part through the hole is worth a share of 10. A part hidden from the camera earns
            // nothing, so hiding a limb behind your back can't beat fitting it through the hole.
            r.delta = parts.isEmpty ? 0 : Judge.scaled(CGFloat(inside) / CGFloat(parts.count), outOf: 10)
            if counted == 0 {
                r.lines = [ScoreLine("Couldn't see your body", 0, symbol: "eye.slash.fill")]
            } else {
                let hidden = parts.count - counted
                // The lost points split between the parts that bumped and the parts that were hidden.
                let shares = Judge.spread(10 - r.delta, weights: [CGFloat(bumped.count), CGFloat(hidden)])
                r.lines = [ScoreLine(bumped.isEmpty && hidden == 0 ? "Perfect fit" : "Through the hole", 10,
                                     symbol: "checkmark.circle.fill")]
                r.lines += Judge.touchLines(bumped, lost: shares[0],
                                            by: Judge.Toucher(name: "The wall", verb: "bumped", symbol: "square.grid.3x2.fill"))
                if hidden > 0 && shares[1] > 0 {
                    r.lines.append(ScoreLine("Part of you was hidden", -shares[1], symbol: "eye.slash.fill"))
                }
            }
            if !parts.isEmpty && inside == parts.count {
                r.clean = true
                r.note = "Perfect fit!"
            } else {
                r.note = inside * 2 >= parts.count ? "Squeezed through!" : "Bonk! Hit the wall!"
            }
            out[p.id] = r
        }
        return out
    }

    func banner(phase: RoundPhase) -> String {
        switch phase {
        case .telegraph:
            if slide == 0 { return "Strike the \(template.name) pose!" }
            return "\(template.name) pose, and follow the hole \(slide > 0 ? "→" : "←")"
        case .live: return slide == 0 ? "HERE IT COMES!" : "FOLLOW THE HOLE!"
        case .frozen: return "SNAP!"
        }
    }
}

// MARK: - Laser Grid

final class LaserGridMode: GameMode {
    let kind = ModeKind.laserGrid
    private(set) var telegraphDuration = 2.5
    private(set) var liveDuration = 4.0

    private enum Motion { case horizontal, vertical, spin }
    /// A beam. Blinking ones (stage 5 on) are on for `on` seconds, then off for `off`, and only zap while on.
    private struct Beam {
        var motion: Motion
        var start: CGFloat
        var speed: CGFloat
        var pivot: CGPoint
        var on: Double = 0
        var off: Double = 0
        var phase: Double = 0
    }
    private var beams: [Beam] = []
    private var lo: CGFloat = 0.1, hi: CGFloat = 0.95
    private var aspect: CGFloat = 16.0 / 9.0
    private var thick: CGFloat = 0.014
    private var margin: CGFloat = 0.02
    private var upper = false
    private var hue = 0
    private var visible = CGRect(x: 0, y: 0, width: 1, height: 1)
    /// When the snapshot was taken, seconds after the telegraph started (the planned end unless skipped).
    private var freezeAt: Double = .infinity

    func startRound(_ ctx: RoundContext) {
        aspect = ctx.aspect
        upper = ctx.upperBody
        visible = ctx.visibleRect
        hue = ctx.level / 2
        let area = ctx.playArea
        lo = area.top
        hi = area.bottom
        let i = ctx.level, r = ctx.round
        thick = (0.013 + 0.0006 * CGFloat(i)) * ctx.hf
        margin = ctx.unit * 0.03
        telegraphDuration = max(1.8, 2.4 - 0.04 * Double(i)) + ctx.settings.tvDelay
        // The lasers fire on SNAP!, at the end of "Joooom" (Kelvin, 2026-12-11), a little sooner stage by stage.
        liveDuration = max(2.4, 3.8 - 0.1 * Double(i) - 0.05 * Double(r))
        freezeAt = endTime
        // More beams and faster ones stage by stage; spinners from stage 3 (two from stage 7), blinkers from stage 5.
        let count = min(6, 2 + i / 3 + r / 2)
        let speedUp = 1 + CGFloat(i) * 0.08 + CGFloat(r) * 0.05
        let spinners = i >= 6 ? 2 : (i >= 2 ? 1 : 0)
        let blinkers = i >= 4 ? (i >= 5 ? 2 : 1) : 0
        beams = (0..<count).map { k in
            let sign: CGFloat = Bool.random() ? 1 : -1
            var b: Beam
            if k < spinners {
                b = Beam(motion: .spin, start: CGFloat.random(in: 0...(2 * .pi)),
                         speed: CGFloat.random(in: 0.5...0.85) * (1 + 0.04 * CGFloat(i)) * sign,
                         pivot: visible.holding(CGPoint(x: CGFloat.random(in: 0.3...0.7), y: (lo + hi) / 2)))
            } else if Bool.random() {
                b = Beam(motion: .horizontal, start: clamp(CGFloat.random(in: lo...hi), visible.minY, visible.maxY),
                         speed: CGFloat.random(in: 0.08...0.15) * ctx.hf * speedUp * sign, pivot: .zero)
            } else {
                b = Beam(motion: .vertical, start: clamp(CGFloat.random(in: 0.05...0.95), visible.minX, visible.maxX),
                         speed: CGFloat.random(in: 0.07...0.13) * ctx.wf * speedUp * sign, pivot: .zero)
            }
            if k >= spinners && k < spinners + blinkers {
                b.on = Double.random(in: 0.9...1.4)
                b.off = Double.random(in: 0.5...0.8)
                b.phase = Double.random(in: 0...2)
            }
            return b
        }
    }

    private func seg(_ b: Beam, t: Double) -> Seg {
        let t = CGFloat(t)
        switch b.motion {
        case .horizontal:
            let y = bounce(b.start + b.speed * t, lo, hi)
            return Seg(a: CGPoint(x: -0.05, y: y), b: CGPoint(x: 1.05, y: y), r: thick)
        case .vertical:
            let x = bounce(b.start + b.speed * t, 0.03, 0.97)
            return Seg(a: CGPoint(x: x, y: lo - 0.08), b: CGPoint(x: x, y: hi + 0.08), r: thick)
        case .spin:
            let a = b.start + b.speed * t, len: CGFloat = 2.0
            let dx = cos(a) * len / aspect, dy = sin(a) * len
            return Seg(a: CGPoint(x: b.pivot.x - dx, y: b.pivot.y - dy), b: CGPoint(x: b.pivot.x + dx, y: b.pivot.y + dy), r: thick)
        }
    }

    private func isOn(_ b: Beam, _ t: Double) -> Bool {
        guard b.on > 0 else { return true }
        return (t + b.phase).truncatingRemainder(dividingBy: b.on + b.off) < b.on
    }

    private var endTime: Double { telegraphDuration + liveDuration }
    /// Where the beams were in the snapshot photo (the end, unless the round was skipped early).
    private var judgeTime: Double { min(freezeAt, endTime) }

    func setFreeze(at secondsIntoRound: Double) { freezeAt = secondsIntoRound }

    func items(phase: RoundPhase, progress: Double) -> [DrawItem] {
        let t: Double
        switch phase {
        case .telegraph: t = progress * telegraphDuration
        case .live: t = telegraphDuration + progress * liveDuration
        case .frozen: t = judgeTime
        }
        // Only the emitters and dotted lines until the snap; the beams fire on SNAP!.
        return beams.map { .laser(seg($0, t: t), armed: phase != .telegraph && isOn($0, t), fire: phase == .frozen && isOn($0, t), hue: hue) }
    }

    func judge(poses: [Int: Pose], outlines: [Int: [CGPoint]], players: [Player], settings: GameSettings) -> [Int: RoundResult] {
        // A blinking beam that is off at the snapshot can't zap anyone.
        let finals = beams.filter { isOn($0, judgeTime) }.map { seg($0, t: judgeTime) }
        let parts = BodyPart.scored(upperBodyOnly: upper)
        var out: [Int: RoundResult] = [:]
        for p in players {
            guard let pose = poses[p.id] else {
                out[p.id] = RoundResult.notSeen
                continue
            }
            let hit = Judge.partsHit(pose, parts: parts) { pt in finals.contains { $0.distance(to: pt, aspect: aspect) <= $0.r + margin } }
            var r = RoundResult()
            r.streakEligible = true
            r.hitPoints = Judge.points(hit, pose)
            r.delta = Judge.dodgePoints(hit, outOf: 10)
            let laser = Judge.Toucher(name: "A laser", verb: "zapped", symbol: "bolt.fill")
            r.lines = Judge.dodgeLines(Dictionary(uniqueKeysWithValues: hit.map { ($0, laser) }), outOf: 10)
            r.clean = hit.isEmpty
            if hit.isEmpty {
                r.note = "Untouched!"
            } else {
                r.note = hit.contains(.head) ? "Zapped on the head!" : (r.delta >= 7 ? "Just grazed!" : "Zapped!")
            }
            out[p.id] = r
        }
        return out
    }

    func banner(phase: RoundPhase) -> String {
        switch phase {
        case .telegraph: return beams.contains { $0.on > 0 } ? "Watch the blinking ones..." : "Lasers warming up..."
        case .live: return "STAY OFF THE LINES!"
        case .frozen: return "ZAP!"
        }
    }
}

// MARK: - Mirror Me

final class MirrorMeMode: GameMode {
    let kind = ModeKind.mirrorMe
    private(set) var telegraphDuration = 4.0
    private(set) var liveDuration = 2.8

    /// nil = Jom Bot leads (solo play, two-pose rounds, or the leader isn't in view).
    private var leaderID: Int?
    private var leaderName = ""
    private var bot = PoseTemplate.all[0]
    /// The pose to copy, in camera-height units (x stretched by aspect).
    private var target: [Joint: CGPoint] = [:]
    /// The same pose fitted into a unit square, for the card on screen.
    private var card: [Joint: CGPoint] = [:]
    private var leaderLatest: Pose?
    private var aspect: CGFloat = 16.0 / 9.0
    private var upper = false
    /// Stage 5 on: the card hides once the copying starts, so players copy from memory.
    private var memory = false
    /// Stage 7 on: Jom Bot shows a second pose halfway through, and both count.
    private var second: PoseTemplate?
    private var switchAt: Double = 0
    private var onSecond = false
    private var firstScores: [Int: CGFloat] = [:]
    /// The match that scores nothing and the match that scores full marks: stricter stage by stage.
    private var zeroAt: CGFloat = 0.4
    private var fullAt: CGFloat = 0.85

    func startRound(_ ctx: RoundContext) {
        aspect = ctx.aspect
        upper = ctx.upperBody
        let i = ctx.level, r = ctx.round
        bot = PoseTemplate.pick(upperBody: upper, level: i, avoid: bot.name)
        second = nil
        if i >= 6 && (r % 2 == 1 || i >= 8) {
            second = PoseTemplate.pick(upperBody: upper, level: i, avoid: bot.name)
        }
        let ps = ctx.players
        let leader: Player? = ps.count >= 2 && second == nil ? ps[r % ps.count] : nil
        leaderID = leader?.id
        leaderName = leader?.name ?? ""
        memory = i >= 4
        zeroAt = 0.4 + 0.02 * CGFloat(i)
        fullAt = 0.85 + 0.01 * CGFloat(i)
        leaderLatest = nil
        target = [:]
        card = [:]
        onSecond = false
        firstScores = [:]
        if leaderID == nil { useBot() }
        telegraphDuration = (leaderID == nil ? 2.6 : 3.8) + ctx.settings.tvDelay
        let copy = max(1.6, 3.0 - 0.12 * Double(i) - 0.05 * Double(r))
        switchAt = copy
        liveDuration = second == nil ? copy : copy * 2
    }

    private func useBot() {
        leaderID = nil
        target = bot.points
        card = PoseMatch.fit(bot.points)
    }

    /// 0...1: a similarity turned into this stage's grade.
    private func grade(_ s: CGFloat) -> CGFloat { clamp((s - zeroAt) / (fullAt - zeroAt), 0, 1) }

    func tick(phase: RoundPhase, elapsed: Double, players: [Player]) {
        switch phase {
        case .telegraph:
            guard let id = leaderID else { return }
            if let pose = players.first(where: { $0.id == id })?.pose {
                leaderLatest = pose
                card = PoseMatch.fit(PoseMatch.hu(pose, aspect: aspect))
            }
        case .live:
            // The leader's pose locks in when the copying starts.
            if target.isEmpty {
                if let pose = leaderLatest, pose.points.count >= 8 {
                    target = PoseMatch.hu(pose, aspect: aspect)
                    card = PoseMatch.fit(target)
                } else {
                    useBot()
                }
            }
            // Two-pose rounds: the first pose is judged at the switch, then the second one shows.
            if let next = second, !onSecond, elapsed >= switchAt {
                for p in players {
                    guard let pose = p.pose, let s = PoseMatch.similarity(target, PoseMatch.hu(pose, aspect: aspect), upper: upper) else { continue }
                    firstScores[p.id] = s.score
                }
                onSecond = true
                target = next.points
                card = PoseMatch.fit(next.points)
                SoundFX.shared.tick()
            }
        case .frozen:
            break
        }
    }

    func items(phase: RoundPhase, progress: Double) -> [DrawItem] {
        let color = leaderID ?? -1
        switch phase {
        case .telegraph:
            let label = leaderID != nil ? "\(leaderName), strike a pose!" : (memory ? "Remember Jom Bot!" : "Copy Jom Bot!")
            return [.mirrorTarget(points: card, color: color, live: false, label: label)]
        case .live:
            if memory && !onSecond { return [.mirrorTarget(points: [:], color: color, live: true, label: "From memory!")] }
            return [.mirrorTarget(points: card, color: color, live: true, label: onSecond ? "Now this one!" : "Copy this!")]
        case .frozen:
            return [.mirrorTarget(points: card, color: color, live: true, label: "Copy this!")]
        }
    }

    func judge(poses: [Int: Pose], outlines: [Int: [CGPoint]], players: [Player], settings: GameSettings) -> [Int: RoundResult] {
        var out: [Int: RoundResult] = [:]
        var copies: [Int] = []
        for p in players where p.id != leaderID {
            guard let pose = poses[p.id] else {
                out[p.id] = RoundResult.notSeen
                continue
            }
            var r = RoundResult()
            r.streakEligible = true
            guard let s = PoseMatch.similarity(target, PoseMatch.hu(pose, aspect: aspect), upper: upper) else {
                r.note = "Can't see your arms!"
                r.lines = [ScoreLine("Couldn't see your arms", 0, symbol: "eye.slash.fill")]
                out[p.id] = r
                copies.append(0)
                continue
            }
            let now = grade(s.score)
            r.hitPoints = s.off.compactMap { pose[$0] }
            r.goodPoints = pose.points.filter { !s.off.contains($0.key) }.map(\.value)
            if second != nil && onSecond {
                // Each pose is worth 5. (Skipped before the switch, only the first pose was ever shown,
                // so it is judged out of 10 below instead of against a pose nobody saw.)
                let first = grade(firstScores[p.id] ?? 0)
                r.delta = Judge.scaled(first, outOf: 5) + Judge.scaled(now, outOf: 5)
                r.lines = [ScoreLine("First pose copied", Judge.scaled(first, outOf: 5), symbol: "figure.arms.open"),
                           ScoreLine("Second pose copied", Judge.scaled(now, outOf: 5), symbol: "figure.arms.open")]
                r.clean = first >= 1 && now >= 1
                r.note = r.clean ? "Both poses perfect!" : (r.delta >= 6 ? "Good double!" : "Hmm, not quite!")
            } else {
                r.delta = Judge.scaled(now, outOf: 10)
                r.lines = [ScoreLine(now >= 1 ? "Perfect copy" : "Copied the pose", r.delta, symbol: "figure.arms.open")]
                r.clean = now >= 1
                r.note = r.clean ? "Perfect mirror!" : (now >= 0.6 ? "Close copy!" : "Hmm, not quite!")
            }
            copies.append(r.delta)
            out[p.id] = r
        }
        if let id = leaderID {
            // The leader scores the copiers' average: a pose others can copy beats a weird one.
            var r = RoundResult()
            r.delta = copies.isEmpty ? 0 : Int((Double(copies.reduce(0, +)) / Double(copies.count)).rounded())
            r.lines = [ScoreLine("Leader: how well they copied you", r.delta, symbol: "person.2.fill")]
            r.goodPoints = poses[id].map { Array($0.points.values) } ?? []
            r.note = r.delta >= 6 ? "Great pose, leader!" : "Too tricky to copy!"
            out[id] = r
        }
        return out
    }

    func banner(phase: RoundPhase) -> String {
        switch phase {
        case .telegraph:
            if leaderID != nil { return "\(leaderName) leads!" }
            return second != nil ? "Jom Bot's double pose!" : "Watch Jom Bot..."
        case .live: return onSecond ? "NOW THE NEXT ONE!" : (memory ? "COPY IT FROM MEMORY!" : "COPY IT!")
        case .frozen: return "SNAP!"
        }
    }
}

// MARK: - Paint Splat

final class PaintSplatMode: GameMode {
    let kind = ModeKind.paintSplat
    private(set) var telegraphDuration = 2.5
    private(set) var liveDuration = 5.0

    /// A falling paint ball: team 0 or 1, or -1 for black ink (stage 5 on), which nobody wants.
    private struct Drop { var x: CGFloat; var spawn: Double; var speed: CGFloat; var team: Int; var wobble: Double; var popAt: CGPoint? }
    private var drops: [Drop] = []
    private var radius: CGFloat = 0.05
    private var sway: CGFloat = 0.004
    private var aspect: CGFloat = 16.0 / 9.0
    private var delay: Double = 0
    private var teamOf: [Int: Int] = [:]
    private var heads: [Int: CGPoint] = [:]
    private var good: [Int: [CGPoint]] = [:]
    private var wrong: [Int: [CGPoint]] = [:]
    private var inked: [Int: [CGPoint]] = [:]
    /// Stage 7 on: the colors swap partway through (seconds into the live part).
    private var swapAt: Double?
    private var swapped = false
    private var visible = CGRect(x: 0, y: 0, width: 1, height: 1)

    static let teamColors = [Color(red: 1.0, green: 0.3, blue: 0.35), Color(red: 0.15, green: 0.6, blue: 1.0)]
    static let teamNames = ["Red", "Blue"]
    static let inkColor = Color(red: 0.13, green: 0.11, blue: 0.18)
    /// The paint balls: Kenney Minigolf balls and a Pirate cannon ball for the ink (CC0).
    static let ballArt = ["BallRed", "BallBlue"]
    static let inkArt = "BallInk"

    func startRound(_ ctx: RoundContext) {
        aspect = ctx.aspect
        visible = ctx.visibleRect
        delay = ctx.seenDelay
        let i = ctx.level, r = ctx.round
        telegraphDuration = 2.4 + ctx.settings.tvDelay
        liveDuration = 4.5 + min(1.5, Double(r) * 0.2)
        // More, faster, smaller and wobblier drops stage by stage.
        radius = clamp(ctx.unit * 0.075 * (1 - 0.03 * CGFloat(i)), 0.03, 0.1)
        sway = i >= 2 ? 0.012 + 0.004 * CGFloat(i - 2) : 0.004
        teamOf = [:]
        for (k, p) in ctx.players.sorted(by: { $0.id < $1.id }).enumerated() { teamOf[p.id] = k % 2 }
        let solo = ctx.players.count < 2
        let count = min(24, 8 + i + 2 * r)
        let inks = i >= 4 ? min(4, (i >= 5 ? 2 : 1) + r / 2) : 0
        let live = liveDuration
        let speedUp = ctx.hf * (1 + 0.05 * CGFloat(i) + 0.04 * CGFloat(r))
        drops = []
        for k in 0..<(count + inks) {
            let team = k >= count ? -1 : (solo ? (Double.random(in: 0...1) < 0.6 ? 0 : 1) : Int.random(in: 0...1))
            drops.append(Drop(x: clamp(CGFloat.random(in: 0.08...0.92), visible.minX, visible.maxX),
                              spawn: Double.random(in: 0...(live - 1.2)),
                              speed: CGFloat.random(in: 0.25...0.4) * speedUp, team: team,
                              wobble: Double.random(in: 0...6), popAt: nil))
        }
        swapAt = i >= 6 ? live * Double.random(in: 0.4...0.6) : nil
        swapped = false
        good = [:]
        wrong = [:]
        inked = [:]
        heads = [:]
    }

    /// The color this player pops now (it flips when the colors swap).
    private func team(of id: Int) -> Int { (teamOf[id] ?? 0) ^ (swapped ? 1 : 0) }

    private func pos(_ d: Drop, _ t: Double) -> CGPoint? {
        guard t >= d.spawn else { return nil }
        let y = -radius + d.speed * CGFloat(t - d.spawn)
        guard y < 1.1 else { return nil }
        return CGPoint(x: d.x + CGFloat(sin(t * 2.5 + d.wobble)) * sway, y: y)
    }

    func tick(phase: RoundPhase, elapsed: Double, players: [Player]) {
        for p in players { if let h = p.pose?.head { heads[p.id] = h } }
        guard phase == .live else { return }
        if let s = swapAt, !swapped, elapsed >= s + delay {
            swapped = true
            SoundFX.shared.chime()
        }
        // Players react to what the TV shows, a moment behind.
        let seen = elapsed - delay
        let reach: [Joint] = [.leftWrist, .rightWrist, .leftElbow, .rightElbow, .nose]
        for k in drops.indices where drops[k].popAt == nil {
            guard let c = pos(drops[k], seen) else { continue }
            for p in players {
                guard let pose = p.pose else { continue }
                if reach.compactMap({ pose[$0] }).contains(where: { hdist($0, c, aspect) <= radius * 1.3 }) {
                    drops[k].popAt = c
                    if drops[k].team < 0 {
                        inked[p.id, default: []].append(c)
                        SoundFX.shared.hit()
                    } else if drops[k].team == team(of: p.id) {
                        good[p.id, default: []].append(c)
                        SoundFX.shared.good()
                    } else {
                        wrong[p.id, default: []].append(c)
                        SoundFX.shared.hit()
                    }
                    break
                }
            }
        }
    }

    func items(phase: RoundPhase, progress: Double) -> [DrawItem] {
        var out: [DrawItem] = []
        switch phase {
        case .telegraph:
            // The first drops waiting at the top.
            for d in drops where d.spawn < 0.8 {
                if d.team < 0 { out.append(.avoid(center: CGPoint(x: d.x, y: radius * 1.2), size: radius * 2.8)) }
                out.append(.blob(center: CGPoint(x: d.x, y: radius * 1.2), radius: radius, team: d.team, popped: false, ghost: true))
            }
        case .live, .frozen:
            let t = phase == .frozen ? liveDuration : progress * liveDuration
            for d in drops {
                if let p = d.popAt {
                    out.append(.blob(center: p, radius: radius, team: d.team, popped: true, ghost: false))
                } else if let c = pos(d, t) {
                    // Black ink carries a "don't touch" mark.
                    if d.team < 0 { out.append(.avoid(center: c, size: radius * 2.8)) }
                    out.append(.blob(center: c, radius: radius, team: d.team, popped: false, ghost: false))
                }
            }
        }
        // Each player's color over their head (it changes when the colors swap).
        for (id, h) in heads.sorted(by: { $0.key < $1.key }) {
            out.append(.badge(center: CGPoint(x: h.x, y: max(0.04, h.y - radius * 2.6)), radius: radius * 0.75, team: team(of: id)))
        }
        return out
    }

    func judge(poses: [Int: Pose], outlines: [Int: [CGPoint]], players: [Player], settings: GameSettings) -> [Int: RoundResult] {
        var out: [Int: RoundResult] = [:]
        for p in players {
            var r = RoundResult()
            let g = good[p.id] ?? [], w = wrong[p.id] ?? [], k = inked[p.id] ?? []
            r.goodPoints = g
            r.hitPoints = w + k
            // +2 for your color, -1 for the wrong one, -2 for ink, inside 0...10.
            r.delta = Judge.capped(g.count * 2 - w.count - k.count * 2)
            let mine = team(of: p.id)
            if !g.isEmpty { r.lines.append(ScoreLine("Popped \(g.count) of your color", g.count * 2, art: Self.ballArt[mine % 2])) }
            if !w.isEmpty { r.lines.append(ScoreLine("Popped \(w.count) of the other color", -w.count, art: Self.ballArt[(mine + 1) % 2])) }
            if !k.isEmpty { r.lines.append(ScoreLine("Popped \(k.count) black ink", -k.count * 2, art: Self.inkArt)) }
            r.streakEligible = poses[p.id] != nil || !(g.isEmpty && w.isEmpty && k.isEmpty)
            if g.isEmpty && w.isEmpty && k.isEmpty {
                r.note = poses[p.id] == nil ? "Not seen" : "No splats!"
                r.lines = [poses[p.id] == nil ? .notSeen() : ScoreLine("No paint popped", 0, art: Self.ballArt[mine % 2])]
            } else if w.isEmpty && k.isEmpty {
                r.clean = g.count >= 3
                r.note = g.count >= 5 ? "Splat-tastic!" : "\(g.count) splats!"
            } else {
                r.note = k.isEmpty ? "Oops, wrong color!" : "Inky!"
            }
            out[p.id] = r
        }
        return out
    }

    func banner(phase: RoundPhase) -> String {
        switch phase {
        case .telegraph:
            if teamOf.count >= 2 { return "Find your team color!" }
            return "Pop the \(Self.teamNames[team(of: teamOf.keys.first ?? 0)].uppercased()) ones!"
        case .live:
            guard swapped else { return "SPLAT!" }
            if teamOf.count >= 2 { return "SWAP! Pop the other color!" }
            return "SWAP! Pop the \(Self.teamNames[team(of: teamOf.keys.first ?? 0)].uppercased()) ones!"
        case .frozen: return "SNAP!"
        }
    }
}

// MARK: - Hot Potato

/// What gets passed around in Hot Potato, one per world: Kenney models (CC0) rendered to PNG.
enum HotItem: Int, CaseIterable {
    case bomb, pineapple, pumpkin, present, megaBomb

    var sprite: String { ["ItemBomb", "FoodPineapple", "SpookyPumpkin", "GiftRoundA", "ItemBomb"][rawValue] }
}

final class HotPotatoMode: GameMode {
    let kind = ModeKind.hotPotato
    private(set) var telegraphDuration = 2.5
    private(set) var liveDuration = 5.0

    /// One hot potato. It hops from head to head; on sticky stages it clings to a head for a moment first.
    private struct Potato {
        var at: CGPoint
        var on: Int?
        var landedAt: Double = 0
        var nextHop: Double = 0.3
        var escaped = false
    }
    private var potatoes: [Potato] = []
    private var interval: Double = 1.0
    private var stick: Double = 0
    private var radius: CGFloat = 0.1
    private var aspect: CGFloat = 16.0 / 9.0
    private var delay: Double = 0
    private var fuse: Double = 1
    private var look = HotItem.bomb
    /// How often it landed on each player, and how often they got out from under it in time.
    private var landings: [Int: Int] = [:]
    private var escapes: [Int: Int] = [:]
    private var visible = CGRect(x: 0, y: 0, width: 1, height: 1)

    func startRound(_ ctx: RoundContext) {
        aspect = ctx.aspect
        visible = ctx.visibleRect
        look = HotItem(rawValue: ctx.level / 2) ?? .bomb
        delay = ctx.seenDelay
        let i = Double(ctx.level), r = Double(ctx.round)
        telegraphDuration = 2.2 + ctx.settings.tvDelay
        // A shorter fuse from stage 3, quicker hops and a bigger blast stage by stage.
        let fuseScale = ctx.level >= 2 ? 0.85 : 1.0
        liveDuration = Double.random(in: 3.5...(5.0 + min(1.5, r * 0.2))) * fuseScale
        interval = max(0.55, 1.1 - 0.06 * i - 0.03 * r)
        stick = ctx.level >= 4 ? (ctx.level >= 5 ? 0.7 : 0.45) : 0
        radius = clamp(ctx.unit * (0.16 + 0.008 * CGFloat(ctx.level)), 0.06, 0.3)
        let count = ctx.level >= 6 && ctx.players.count >= 2 ? 2 : 1
        let startY = max(radius + 0.03, ctx.avgHeadY - 0.2 * ctx.hf)
        potatoes = (0..<count).map { k in
            Potato(at: visible.holding(CGPoint(x: count == 1 ? 0.5 : 0.35 + 0.3 * CGFloat(k), y: startY)),
                   nextHop: 0.3 + 0.45 * Double(k))
        }
        fuse = 1
        landings = [:]
        escapes = [:]
    }

    func tick(phase: RoundPhase, elapsed: Double, players: [Player]) {
        guard phase == .live else { return }
        fuse = max(0, 1 - elapsed / liveDuration)
        var heads: [Int: CGPoint] = [:]
        for p in players { if let h = p.pose?.head { heads[p.id] = h } }
        for k in potatoes.indices {
            var pot = potatoes[k]
            // Sticky landings: it rides along on that head for a moment.
            if let id = pot.on, elapsed < pot.landedAt + stick, let h = heads[id] { pot.at = h }
            // Got out from under it (counted once it has stopped sticking and the TV has caught up).
            if let id = pot.on, !pot.escaped, elapsed >= pot.landedAt + stick + delay,
               let h = heads[id], hdist(h, pot.at, aspect) > radius * 1.1 {
                pot.escaped = true
                escapes[id, default: 0] += 1
            }
            // No new hops near the end, so whoever is under it has a moment to get out.
            if elapsed >= pot.nextHop && elapsed < liveDuration - (0.8 + stick + delay) {
                let taken = Set(potatoes.indices.filter { $0 != k }.compactMap { potatoes[$0].on })
                let candidates = players.filter { heads[$0.id] != nil && !taken.contains($0.id) }
                // It lands on whoever has had it least, so everyone gets their turn.
                let fewest = candidates.map { landings[$0.id] ?? 0 }.min() ?? 0
                let pool = candidates.filter { (landings[$0.id] ?? 0) == fewest && ($0.id != pot.on || candidates.count == 1) }
                if let pick = (pool.isEmpty ? candidates : pool).randomElement(), let h = heads[pick.id] {
                    pot.at = h
                    pot.on = pick.id
                    pot.landedAt = elapsed
                    pot.escaped = false
                    landings[pick.id, default: 0] += 1
                    SoundFX.shared.tick()
                }
                pot.nextHop = elapsed + interval * Double.random(in: 0.8...1.2)
            }
            potatoes[k] = pot
        }
    }

    func items(phase: RoundPhase, progress: Double) -> [DrawItem] {
        potatoes.map { pot -> DrawItem in
            .bomb(center: pot.at, radius: radius, fuse: phase == .telegraph ? 1 : (phase == .frozen ? 0 : fuse),
                  landed: pot.on != nil && phase != .telegraph, look: look.rawValue)
        }
    }

    func judge(poses: [Int: Pose], outlines: [Int: [CGPoint]], players: [Player], settings: GameSettings) -> [Int: RoundResult] {
        var out: [Int: RoundResult] = [:]
        for p in players {
            guard let pose = poses[p.id], let head = pose.head else {
                out[p.id] = RoundResult.notSeen
                continue
            }
            var r = RoundResult()
            r.streakEligible = true
            let boom = potatoes.contains { hdist(head, $0.at, aspect) <= radius * 1.1 }
            // 7 for being clear at the boom, 3 for getting out from under it each time it landed on you.
            let landed = landings[p.id] ?? 0, got = min(landed, escapes[p.id] ?? 0)
            let escapePoints = landed == 0 ? 3 : Int((3 * Double(got) / Double(landed)).rounded())
            r.delta = (boom ? 0 : 7) + escapePoints
            r.lines = [boom ? ScoreLine("Under the \(ArtName.of(look.sprite).lowercased()) at the BOOM", 0, art: look.sprite)
                            : ScoreLine("Safe at the BOOM", 7, symbol: "checkmark.shield.fill"),
                       landed == 0 ? ScoreLine("It never landed on you", 3, symbol: "figure.run")
                                   : ScoreLine("Got out from under it \(got) of \(landed)", escapePoints, symbol: "figure.run")]
            r.clean = !boom && got == landed
            if boom {
                r.lostLife = true
                r.hitPoints = BodyPart.head.joints.compactMap { pose[$0] }
                r.note = "BOOM!"
            } else {
                r.goodPoints = [head]
                r.note = landed > 0 && got == landed ? "Slippery! Safe!" : "Phew, safe!"
            }
            out[p.id] = r
        }
        return out
    }

    func banner(phase: RoundPhase) -> String {
        switch phase {
        case .telegraph: return potatoes.count > 1 ? "Two fuses are lit..." : "The fuse is lit..."
        case .live: return stick > 0 ? "IT'S STICKY! GET OUT!" : "GET OUT FROM UNDER IT!"
        case .frozen: return "BOOM!"
        }
    }
}

// MARK: - Rubber Band Jump (lompat getah)

final class RubberBandMode: GameMode {
    let kind = ModeKind.rubberBand
    private(set) var telegraphDuration = 2.8
    private(set) var liveDuration = 3.2

    private enum Level {
        case ankle, shin, knee, head, shoulder
        var low: Bool { [.ankle, .shin, .knee].contains(self) }
        /// How far (in body heights) feet must rise, or the nose must drop.
        var need: CGFloat {
            switch self {
            case .ankle: return 0.05
            case .shin: return 0.09
            case .knee: return 0.13
            case .head: return 0.07
            case .shoulder: return 0.14
            }
        }
        var name: String {
            switch self {
            case .ankle: return "Ankle"
            case .shin: return "Shin"
            case .knee: return "Knee"
            case .head: return "Head"
            case .shoulder: return "Shoulder"
            }
        }
    }

    /// One sweep of the knot across the screen. Most rounds have one; "Jump, then duck!" rounds have two.
    private struct Pass { let level: Level; let leftToRight: Bool; let start: Double; let span: Double; let y: CGFloat }
    private struct Ref { let foot: CGFloat; let nose: CGFloat; let h: CGFloat }
    /// One player's try at one pass: the best clearance so far (1 = just enough) and, once the knot has gone
    /// by, whether they made it.
    private struct Try { var best: CGFloat = 0; var result: Bool?; var caught: [CGPoint] = [] }
    private var passes: [Pass] = []
    private var refs: [Int: Ref] = [:]
    private var tries: [Int: [Try]] = [:]
    private var delay: Double = 0
    /// Stage 7 on: the band bobs up and down by this much (body heights).
    private var wiggle: CGFloat = 0
    private var avgH: CGFloat = 0.6
    private var knotX: CGFloat = 0
    private var current = 0
    private var aspect: CGFloat = 16.0 / 9.0
    private var look = 0

    /// The band heights a stage uses. Tabletop players sit, so they only duck.
    private static func levels(stage i: Int, upper: Bool) -> [Level] {
        if upper { return i < 3 ? [.head] : (i < 8 ? [.head, .shoulder] : [.shoulder]) }
        switch i {
        case 0, 1: return [.ankle, .head]
        case 2: return [.ankle, .shin, .head]
        case 3, 4: return [.shin, .head, .shoulder]
        case 5, 6, 7: return [.shin, .knee, .head, .shoulder]
        default: return [.knee, .shoulder]
        }
    }

    func startRound(_ ctx: RoundContext) {
        aspect = ctx.aspect
        look = ctx.level / 2
        let i = ctx.level, r = ctx.round
        delay = ctx.seenDelay
        telegraphDuration = max(2.0, 2.6 - 0.04 * Double(i)) + delay
        let span = max(1.6, 3.0 - 0.1 * Double(i) - 0.05 * Double(r))
        let pool = Self.levels(stage: i, upper: ctx.upperBody)
        let lows = pool.filter(\.low), highs = pool.filter { !$0.low }
        // "Jump, then duck!" from stage 5: every other round at first, every round from stage 8.
        let double = i >= 4 && (r % 2 == 1 || i >= 7) && !highs.isEmpty
        var levels: [Level] = [pool[r % pool.count]]
        if double {
            levels = lows.isEmpty ? [highs[0], highs[highs.count - 1]] : [lows.randomElement() ?? .ankle, highs.randomElement() ?? .head]
        }
        refs = [:]
        var hs: [CGFloat] = []
        for p in ctx.players {
            guard let pose = p.pose else { continue }
            let h = Judge.bodyHeight(pose, aspect: aspect, fallback: ctx.unit)
            let foot = pose.footY ?? min(0.98, (pose.head?.y ?? 0.3) + h * 0.95)
            let nose = pose.head?.y ?? 0.3
            refs[p.id] = Ref(foot: foot, nose: nose, h: h)
            hs.append(h)
        }
        avgH = hs.isEmpty ? ctx.unit : hs.reduce(0, +) / CGFloat(hs.count)
        let ltr = r % 2 == 0
        passes = levels.enumerated().map { k, lv in
            Pass(level: lv, leftToRight: k % 2 == 0 ? ltr : !ltr, start: Double(k) * span, span: span, y: bandY(lv))
        }
        liveDuration = span * Double(passes.count) + delay
        wiggle = i >= 6 ? 0.03 + 0.005 * CGFloat(i - 6) : 0
        tries = [:]
        for id in refs.keys { tries[id] = Array(repeating: Try(), count: passes.count) }
        knotX = ltr ? 0 : 1
        current = 0
    }

    /// Where the band hangs for a height: just above the feet for jumps, just below the noses for ducks.
    private func bandY(_ lv: Level) -> CGFloat {
        let ys = refs.values.map { lv.low ? $0.foot - $0.h * lv.need * 1.4 : $0.nose + $0.h * lv.need - $0.h * 0.03 }
        return ys.isEmpty ? (lv.low ? 0.85 : 0.3) : ys.reduce(0, +) / CGFloat(ys.count)
    }

    /// How far the band has bobbed up (body heights) at time t of the live part.
    private func bob(_ t: Double) -> CGFloat { wiggle * CGFloat(sin(t * 2 * .pi / 1.3)) }

    /// How high the feet rose (jumps) or how far the nose dropped (ducks), as a share of what's needed.
    private func clearance(_ pose: Pose, _ ref: Ref, _ lv: Level, bob: CGFloat) -> CGFloat {
        let need = max(0.02, lv.low ? lv.need + bob : lv.need - bob)
        if lv.low {
            guard let lowest = [pose[.leftAnkle], pose[.rightAnkle]].compactMap({ $0?.y }).max() else { return 0 }
            return (ref.foot - lowest) / ref.h / need
        }
        guard let nose = pose.head?.y else { return 0 }
        return (nose - ref.nose) / ref.h / need
    }

    private func knot(_ p: Pass, at t: Double) -> CGFloat {
        let x = CGFloat(min(1.1, max(-0.1, (t - p.start) / p.span * 1.2 - 0.1)))
        return p.leftToRight ? x : 1 - x
    }

    func tick(phase: RoundPhase, elapsed: Double, players: [Player]) {
        guard phase == .live, !passes.isEmpty else { return }
        current = passes.lastIndex(where: { elapsed >= $0.start }) ?? 0
        knotX = knot(passes[current], at: elapsed)
        // Judge against where the knot was on the TV a moment ago.
        let seen = elapsed - delay
        for (k, pass) in passes.enumerated() {
            let kx = knot(pass, at: seen)
            for p in players {
                guard let pose = p.pose, let ref = refs[p.id], var t = tries[p.id]?[k], t.result == nil else { continue }
                let window = 0.07 / aspect + pose.bounds.width / 2
                let d = (kx - pose.center.x) * (pass.leftToRight ? 1 : -1)
                if abs(d) <= window {
                    let c = clearance(pose, ref, pass.level, bob: bob(seen))
                    if c >= 1 && t.best < 1 { SoundFX.shared.good() }
                    t.best = max(t.best, c)
                } else if d > window {
                    t.result = t.best >= 1
                    if t.best < 1 {
                        t.caught = pass.level.low ? [pose[.leftAnkle], pose[.rightAnkle]].compactMap { $0 }
                                                  : BodyPart.head.joints.compactMap { pose[$0] }
                    }
                }
                tries[p.id]?[k] = t
            }
        }
    }

    func items(phase: RoundPhase, progress: Double) -> [DrawItem] {
        guard !passes.isEmpty else { return [] }
        switch phase {
        case .telegraph:
            let p = passes[0]
            return [.band(y: p.y, knotX: p.leftToRight ? 0 : 1, low: p.level.low, solid: false, look: look)]
        case .live:
            let p = passes[min(current, passes.count - 1)]
            let lift = bob(progress * liveDuration) * avgH
            return [.band(y: p.y - lift, knotX: knotX, low: p.level.low, solid: true, look: look)]
        case .frozen:
            let p = passes[passes.count - 1]
            return [.band(y: p.y, knotX: p.leftToRight ? 1.1 : -0.1, low: p.level.low, solid: true, look: look)]
        }
    }

    func judge(poses: [Int: Pose], outlines: [Int: [CGPoint]], players: [Player], settings: GameSettings) -> [Int: RoundResult] {
        var out: [Int: RoundResult] = [:]
        for p in players {
            var r = RoundResult()
            guard var ts = tries[p.id], let ref = refs[p.id] else {
                out[p.id] = .notSeen
                continue
            }
            r.streakEligible = true
            // A pass the knot hadn't finished is judged from the snapshot.
            for k in ts.indices where ts[k].result == nil {
                if let pose = poses[p.id] { ts[k].best = max(ts[k].best, clearance(pose, ref, passes[k].level, bob: 0)) }
                ts[k].result = ts[k].best >= 1
            }
            // One band: cleared 8, with room to spare 10, nearly 3. Two bands: half of that each.
            let single = ts.count == 1
            var points = 0, cleared = 0
            for (k, t) in ts.enumerated() {
                let low = passes[k].level.low
                let move = low ? "Jumped over" : "Ducked under"
                if t.best >= 1 {
                    cleared += 1
                    let v = t.best >= 1.5 ? (single ? 10 : 5) : (single ? 8 : 4)
                    points += v
                    r.lines.append(ScoreLine(t.best >= 1.5 ? "\(move) with room to spare" : "\(move) the band", v, symbol: low ? "figure.jumprope" : "arrow.down.circle.fill"))
                } else if t.best >= 0.6 {
                    points += single ? 3 : 2
                    r.lines.append(ScoreLine("Nearly cleared the band", single ? 3 : 2, symbol: "hand.thumbsup.fill"))
                } else {
                    r.lines.append(ScoreLine("The band caught you", 0, symbol: "exclamationmark.triangle.fill"))
                }
            }
            r.delta = points
            r.clean = cleared == ts.count
            r.hitPoints = ts.flatMap(\.caught)
            if r.clean {
                r.goodPoints = poses[p.id].map { Array($0.points.values) } ?? []
                if single { r.note = passes[0].level.low ? "Over it!" : "Under it!" } else { r.note = "Over and under!" }
            } else {
                r.note = ts.contains { $0.best >= 0.6 && $0.best < 1 } ? "So close!" : "Caught by the band!"
            }
            out[p.id] = r
        }
        return out
    }

    func banner(phase: RoundPhase) -> String {
        guard !passes.isEmpty else { return "" }
        switch phase {
        case .telegraph:
            if passes.count > 1 { return passes[0].level.low ? "Jump, then duck!" : "Duck, then duck lower!" }
            let lv = passes[0].level
            return lv.low ? "\(lv.name) high: get ready to JUMP!" : "\(lv.name) high: get ready to DUCK!"
        case .live: return passes[min(current, passes.count - 1)].level.low ? "JUMP!" : "DUCK!"
        case .frozen: return "SNAP!"
        }
    }
}

// MARK: - Team Shape

final class TeamShapeMode: GameMode {
    let kind = ModeKind.teamShape
    private(set) var telegraphDuration = 3.5
    private(set) var liveDuration = 3.5
    var needsOutlines: Bool { true }

    private struct LetterShape { let name: String; let tier: Int; let strokes: [[CGPoint]] }
    private static let shapes: [LetterShape] = {
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
        let circle = (0...24).map { i -> CGPoint in
            let a = CGFloat(i) / 24 * 2 * .pi
            return p(0.5 + cos(a) * 0.5, 0.5 + sin(a) * 0.5)
        }
        return [
            LetterShape(name: "T", tier: 0, strokes: [[p(0, 0), p(1, 0)], [p(0.5, 0), p(0.5, 1)]]),
            LetterShape(name: "Y", tier: 0, strokes: [[p(0, 0), p(0.5, 0.45)], [p(1, 0), p(0.5, 0.45)], [p(0.5, 0.45), p(0.5, 1)]]),
            LetterShape(name: "V", tier: 0, strokes: [[p(0, 0), p(0.5, 1)], [p(1, 0), p(0.5, 1)]]),
            LetterShape(name: "L", tier: 0, strokes: [[p(0, 0), p(0, 1)], [p(0, 1), p(1, 1)]]),
            LetterShape(name: "X", tier: 1, strokes: [[p(0, 0), p(1, 1)], [p(1, 0), p(0, 1)]]),
            LetterShape(name: "H", tier: 1, strokes: [[p(0, 0), p(0, 1)], [p(1, 0), p(1, 1)], [p(0, 0.5), p(1, 0.5)]]),
            LetterShape(name: "O", tier: 1, strokes: [circle]),
            LetterShape(name: "A", tier: 2, strokes: [[p(0, 1), p(0.5, 0)], [p(0.5, 0), p(1, 1)], [p(0.22, 0.6), p(0.78, 0.6)]]),
            LetterShape(name: "Z", tier: 2, strokes: [[p(0, 0), p(1, 0)], [p(1, 0), p(0, 1)], [p(0, 1), p(1, 1)]]),
            LetterShape(name: "N", tier: 2, strokes: [[p(0, 1), p(0, 0)], [p(0, 0), p(1, 1)], [p(1, 1), p(1, 0)]]),
            LetterShape(name: "M", tier: 3, strokes: [[p(0, 1), p(0, 0)], [p(0, 0), p(0.5, 0.6)], [p(0.5, 0.6), p(1, 0)], [p(1, 0), p(1, 1)]]),
            LetterShape(name: "W", tier: 3, strokes: [[p(0, 0), p(0.25, 1)], [p(0.25, 1), p(0.5, 0.4)], [p(0.5, 0.4), p(0.75, 1)], [p(0.75, 1), p(1, 0)]]),
            LetterShape(name: "K", tier: 3, strokes: [[p(0, 0), p(0, 1)], [p(1, 0), p(0, 0.5)], [p(0, 0.5), p(1, 1)]]),
        ]
    }()
    /// Shapes one body can make, for solo play.
    private static let soloShapes: Set<String> = ["T", "Y", "V", "X"]
    /// What the dots are, one per world: Kenney models (CC0) rendered to PNG.
    static let tokens = ["ItemCoin", "ItemJewel", "ItemStar", "ItemHeart", "ItemChest"]

    private var shape = TeamShapeMode.shapes[0]
    private var dots: [CGPoint] = []
    private var covered: [Bool] = []
    private var dotR: CGFloat = 0.03
    private var aspect: CGFloat = 16.0 / 9.0
    private var judged = false
    /// Stage 5 on: how far (normalized x) the shape drifts sideways by the snapshot.
    private var drift: CGFloat = 0
    private var token = TeamShapeMode.tokens[0]
    private var visible = CGRect(x: 0, y: 0, width: 1, height: 1)
    /// When the snapshot was taken, seconds after the telegraph started (the planned end unless skipped).
    private var freezeAt: Double = .infinity

    func startRound(_ ctx: RoundContext) {
        aspect = ctx.aspect
        visible = ctx.visibleRect
        judged = false
        let i = ctx.level, r = ctx.round
        token = Self.tokens[max(0, min(4, i / 2))]
        let n = max(1, ctx.poses.count)
        let top = i >= 6 ? 3 : (i >= 4 ? 2 : (i >= 2 ? 1 : 0))
        let pool = Self.shapes.filter { $0.tier <= top && (n > 1 || Self.soloShapes.contains($0.name)) && $0.name != shape.name }
        shape = pool.randomElement() ?? Self.shapes[0]
        telegraphDuration = max(2.4, 3.4 - 0.08 * Double(i)) + ctx.settings.tvDelay
        liveDuration = max(2.4, 3.6 - 0.1 * Double(i) - 0.05 * Double(r))
        freezeAt = telegraphDuration + liveDuration
        let u = ctx.unit
        let wHU = u * (0.55 + 0.45 * CGFloat(n - 1)), hHU = u * (ctx.upperBody ? 0.5 : 0.85)
        let xs = ctx.poses.map(\.center.x)
        let cx = xs.isEmpty ? 0.5 : xs.reduce(0, +) / CGFloat(xs.count)
        let cy = ctx.upperBody ? ctx.avgHeadY + hHU * 0.35 : (ctx.avgHeadY + ctx.avgFootY) / 2
        let w = min(0.9, wHU / aspect), h = min(0.9, hHU)
        // The whole shape inside the part of the picture on screen, so no coin sits in the crop.
        let origin = CGPoint(x: clamp(cx - w / 2, max(0.05, visible.minX), min(0.95 - w, visible.maxX - w)),
                             y: clamp(cy - h / 2, max(0.04, visible.minY), min(0.96 - h, visible.maxY - h)))
        // Smaller, closer coins stage by stage.
        dotR = clamp(u * 0.045 * (1 - 0.03 * CGFloat(i)), 0.012, 0.06)
        let spacing = dotR * (i >= 7 ? 2.25 : 2.6)
        dots = []
        for stroke in shape.strokes {
            for k in 0..<(stroke.count - 1) {
                let a = CGPoint(x: origin.x + stroke[k].x * w, y: origin.y + stroke[k].y * h)
                let b = CGPoint(x: origin.x + stroke[k + 1].x * w, y: origin.y + stroke[k + 1].y * h)
                let steps = max(1, Int((hdist(a, b, aspect) / spacing).rounded()))
                for s in 0...steps {
                    let t = CGFloat(s) / CGFloat(steps)
                    let q = CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
                    if !dots.contains(where: { hdist($0, q, aspect) < spacing * 0.6 }) { dots.append(q) }
                }
            }
        }
        covered = Array(repeating: false, count: dots.count)
        // The drifting shape: players walk along with it.
        drift = 0
        if i >= 4 {
            let step = u * (0.2 + 0.03 * CGFloat(i - 4)) / max(0.2, aspect)
            let fitsRight = origin.x + w + step <= min(0.97, visible.maxX)
            let fitsLeft = origin.x - step >= max(0.03, visible.minX)
            let dir: CGFloat = fitsRight && fitsLeft ? (Bool.random() ? 1 : -1) : (fitsRight ? 1 : -1)
            drift = (fitsRight || fitsLeft) ? step * dir : 0
        }
    }

    func setFreeze(at secondsIntoRound: Double) { freezeAt = secondsIntoRound }

    /// How far the shape had drifted in the snapshot photo (the full drift, unless skipped early).
    private var freezeOffset: CGFloat {
        guard liveDuration > 0 else { return drift }
        let p = min(1, max(0, (min(freezeAt, telegraphDuration + liveDuration) - telegraphDuration) / liveDuration))
        return drift * CGFloat(smooth(p / 0.75))
    }

    private func offset(_ phase: RoundPhase, _ progress: Double) -> CGFloat {
        switch phase {
        case .telegraph: return 0
        case .live: return drift * CGFloat(smooth(progress / 0.75))
        case .frozen: return freezeOffset
        }
    }

    func items(phase: RoundPhase, progress: Double) -> [DrawItem] {
        let dx = offset(phase, progress)
        return [.shapeTarget(dots: dots.map { CGPoint(x: $0.x + dx, y: $0.y) },
                             covered: judged ? covered : Array(repeating: false, count: dots.count),
                             radius: dotR, solid: phase != .telegraph, label: "Make a \(shape.name)!", token: token)]
    }

    func judge(poses: [Int: Pose], outlines: [Int: [CGPoint]], players: [Player], settings: GameSettings) -> [Int: RoundResult] {
        // Each dot goes to whoever covers it most closely (a joint, or the edge of their outline).
        var owner: [Int?] = Array(repeating: nil, count: dots.count)
        for (k, d0) in dots.enumerated() {
            let d = CGPoint(x: d0.x + freezeOffset, y: d0.y)
            var best = CGFloat.infinity
            for (id, pose) in poses {
                for j in pose.points.values {
                    let dd = hdist(j, d, aspect)
                    if dd <= dotR * 2.2 && dd < best { best = dd; owner[k] = id }
                }
                for o in outlines[id] ?? [] {
                    let dd = hdist(o, d, aspect)
                    if dd <= dotR && dd < best { best = dd; owner[k] = id }
                }
            }
            covered[k] = owner[k] != nil
        }
        judged = true
        let filled = dots.isEmpty ? 0 : CGFloat(covered.filter { $0 }.count) / CGFloat(dots.count)
        let fairShare = CGFloat(dots.count) / CGFloat(max(1, poses.count))
        var out: [Int: RoundResult] = [:]
        for p in players {
            guard poses[p.id] != nil else {
                out[p.id] = RoundResult.notSeen
                continue
            }
            var r = RoundResult()
            r.streakEligible = true
            // 6 for how full the team's shape is, 4 for covering your share of it.
            let mine = dots.indices.filter { owner[$0] == p.id }
            let personal = min(1, CGFloat(mine.count) / max(1, fairShare))
            r.delta = Judge.capped(Int((6 * filled + 4 * personal).rounded()))
            // The two parts, rounded so they add up to the round's points.
            let own = min(r.delta, Int((4 * personal).rounded()))
            r.lines = [ScoreLine("Team shape \(Int(filled * 100))% full", r.delta - own, symbol: "person.3.fill"),
                       ScoreLine("You covered \(mine.count) \(ArtName.of(token).lowercased())\(mine.count == 1 ? "" : "s")", own, art: token)]
            r.goodPoints = mine.map { CGPoint(x: dots[$0].x + freezeOffset, y: dots[$0].y) }
            r.clean = filled >= 0.85
            r.note = r.clean ? "Shape nailed!" : "\(Int(filled * 100))% filled"
            out[p.id] = r
        }
        return out
    }

    func banner(phase: RoundPhase) -> String {
        switch phase {
        case .telegraph: return drift == 0 ? "Make a \(shape.name) together!" : "Make a \(shape.name), it drifts \(drift > 0 ? "→" : "←")"
        case .live: return drift == 0 ? "HOLD THE SHAPE!" : "MOVE WITH IT!"
        case .frozen: return "SNAP!"
        }
    }
}

// MARK: - Rhythm Dodge

final class RhythmDodgeMode: GameMode {
    let kind = ModeKind.rhythmDodge
    private(set) var telegraphDuration = 2.4
    private(set) var liveDuration = 5.0

    /// What slams down, one per world: Kenney models (CC0) rendered to PNG.
    static let crates = ["ItemCrate", "ItemCrateStrong", "GiftCubeB", "IceBlock", "SpaceCrate"]

    /// One slam: when it lands (in beats; x.5 is off the beat) and which lanes it fills.
    private struct Slam { let at: Double; let lanes: [Int] }
    private let beatsPerRound = 8
    private var beat: Double = 0.6
    private var delay: Double = 0
    private var lanes: [CGRect] = []
    private var slams: [Slam] = []
    private var lastSound = -1
    private var judged = 0
    private var clean: [Int: Int] = [:]
    private var misses: [Int: Int] = [:]
    private var combo: [Int: Int] = [:]
    private var hitAt: [Int: [CGPoint]] = [:]
    private var upper = false
    private var crate = RhythmDodgeMode.crates[0]

    func startRound(_ ctx: RoundContext) {
        upper = ctx.upperBody
        let i = ctx.level, r = ctx.round
        crate = Self.crates[max(0, min(4, i / 2))]
        let bpm = min(150, 92 + 6 * Double(i) + 4 * Double(r))
        beat = 60 / bpm
        delay = ctx.seenDelay
        telegraphDuration = beat * 4
        liveDuration = beat * Double(beatsPerRound) + delay + 0.25
        let (top, bottom) = ctx.playArea
        let n = i >= 5 || ctx.players.count >= 3 ? 4 : 3
        let w = 0.94 / CGFloat(n)
        lanes = (0..<n).map { CGRect(x: 0.03 + CGFloat($0) * w, y: top, width: w, height: bottom - top) }
        // Doubles from stage 3, off-beat slams from stage 7, triples (with four lanes) from stage 8.
        slams = (1...beatsPerRound).map { k in
            var at = Double(k)
            if i >= 6 && k >= 2 && Double.random(in: 0..<1) < 0.3 { at -= 0.5 }
            var count = 1
            if i >= 2 && Double.random(in: 0..<1) < min(0.6, 0.3 + 0.05 * Double(i - 2)) { count = 2 }
            if i >= 7 && n == 4 && Double.random(in: 0..<1) < 0.25 { count = 3 }
            return Slam(at: at, lanes: Array((0..<n).shuffled().prefix(min(count, n - 1))))
        }
        lastSound = -1
        judged = 0
        clean = [:]
        misses = [:]
        combo = [:]
        hitAt = [:]
    }

    func tick(phase: RoundPhase, elapsed: Double, players: [Player]) {
        switch phase {
        case .telegraph:
            // Count-in: 1, 2, 3, 4.
            let k = Int(elapsed / beat)
            if k != lastSound && k < 4 {
                lastSound = k
                SoundFX.shared.beat(accent: k == 0)
            }
        case .live:
            let k = Int(elapsed / beat)
            if k != lastSound + 4 && k >= 1 && k <= beatsPerRound {
                lastSound = k - 4
                SoundFX.shared.beat(accent: (k - 1) % 4 == 0)
            }
            // Judge each landing when players see it land on the TV.
            let parts = BodyPart.scored(upperBodyOnly: upper)
            while judged < slams.count && elapsed >= slams[judged].at * beat + delay {
                let zones = slams[judged].lanes.map { lanes[$0].insetBy(dx: 0.01, dy: 0) }
                for p in players {
                    guard let pose = p.pose else { continue }
                    let hit = Judge.partsHit(pose, parts: parts) { pt in zones.contains { $0.contains(pt) } }
                    if hit.isEmpty {
                        clean[p.id, default: 0] += 1
                        combo[p.id, default: 0] += 1
                    } else {
                        misses[p.id, default: 0] += 1
                        combo[p.id] = 0
                        hitAt[p.id] = Judge.points(hit, pose)
                    }
                }
                judged += 1
            }
        case .frozen:
            break
        }
    }

    func items(phase: RoundPhase, progress: Double) -> [DrawItem] {
        if phase == .telegraph {
            // The first slam's warning during the count-in.
            return (slams.first?.lanes ?? []).map { .slam(lanes[$0], warn: true, alpha: 0.25 + 0.5 * progress, crate: crate) }
        }
        let t = phase == .frozen ? Double(beatsPerRound) * beat : progress * liveDuration
        var out: [DrawItem] = []
        for s in slams {
            let land = s.at * beat
            for l in s.lanes {
                if t >= land - beat && t < land {
                    out.append(.slam(lanes[l], warn: true, alpha: 0.3 + 0.6 * (t - (land - beat)) / beat, crate: crate))
                } else if t >= land && t <= land + beat * 0.45 {
                    out.append(.slam(lanes[l], warn: false, alpha: 1, crate: crate))
                }
            }
        }
        let best = combo.values.max() ?? 0
        out.append(.beatMeter(beat: min(beatsPerRound, Int(t / beat)), total: beatsPerRound, combo: best))
        return out
    }

    func judge(poses: [Int: Pose], outlines: [Int: [CGPoint]], players: [Player], settings: GameSettings) -> [Int: RoundResult] {
        var out: [Int: RoundResult] = [:]
        for p in players {
            var r = RoundResult()
            let c = clean[p.id] ?? 0, m = misses[p.id] ?? 0
            guard c + m > 0 else {
                out[p.id] = RoundResult.notSeen
                continue
            }
            r.streakEligible = true
            // +1 for every slam dodged (8 a round), +2 for dodging them all.
            r.delta = Judge.capped(c + (m == 0 ? 2 : 0))
            r.lines = [ScoreLine("Dodged " + Judge.count(c, "1 slam", "slams"), c, symbol: "checkmark.circle.fill")]
            if m == 0 { r.lines.append(ScoreLine("Full combo", 2, symbol: "flame.fill")) }
            else { r.lines.append(ScoreLine(Judge.count(m, "A " + ArtName.of(crate).lowercased() + " got you", ArtName.of(crate).lowercased() + "s got you"), 0, art: crate)) }
            r.hitPoints = hitAt[p.id] ?? []
            r.clean = m == 0
            r.note = m == 0 ? "Full combo!" : "\(c)/\(c + m) beats"
            out[p.id] = r
        }
        return out
    }

    func banner(phase: RoundPhase) -> String {
        switch phase {
        case .telegraph: return "1, 2, 3, 4..."
        case .live: return "DODGE THE BEAT!"
        case .frozen: return "SNAP!"
        }
    }
}

// MARK: - Boss Battle

/// The boss of each world: Kenney models (CC0) rendered to PNG.
enum BossLook: Int, CaseIterable {
    case ghost, skeleton, zombie, vampire, ufo

    var sprite: String { ["SpookyGhost", "SpookySkeleton", "SpookyZombie", "SpookyVampire", "SpaceUfoD"][rawValue] }
    var name: String { ["Ghost", "Skeleton", "Zombie", "Vampire", "UFO"][rawValue] }
}

final class BossBattleMode: GameMode {
    let kind = ModeKind.bossBattle
    private(set) var telegraphDuration = 2.8
    private(set) var liveDuration = 4.0

    /// A weak spot to punch. From stage 5 it circles around `center`.
    private struct WeakSpot { var center: CGPoint; var orbit: CGFloat; var spin: Double; var phase: Double; var hitBy: Int?; var hitAt: CGPoint? }
    private var hp: Double = 10
    private var maxHP: Double = 10
    private var bossNumber = 0
    private var look = BossLook.ghost
    private var bossAt = CGPoint(x: 0.5, y: 0.15)
    private var bossSize: CGFloat = 0.25
    private var spots: [WeakSpot] = []
    private var weakR: CGFloat = 0.04
    /// Slam zones where they start, and how far each one slides by the snapshot (stage 7 on).
    private var zones: [CGRect] = []
    private var slides: [CGFloat] = []
    private var hurtUntil: Double = 0
    private var liveT: Double = 0
    private var delay: Double = 0
    private var aspect: CGFloat = 16.0 / 9.0
    private var upper = false
    private var defeatedThisRound = false
    private var visible = CGRect(x: 0, y: 0, width: 1, height: 1)
    /// When the snapshot was taken, seconds after the telegraph started (the planned end unless skipped).
    private var freezeAt: Double = .infinity

    func startRound(_ ctx: RoundContext) {
        aspect = ctx.aspect
        upper = ctx.upperBody
        visible = ctx.visibleRect
        delay = ctx.seenDelay
        defeatedThisRound = false
        let i = ctx.level, r = ctx.round
        look = BossLook(rawValue: max(0, min(4, i / 2))) ?? .ghost
        if r == 0 {
            // Tougher bosses stage by stage: 15% more health each stage.
            maxHP = Double(max(1, ctx.players.count)) * 2.0 * Double(max(3, ctx.roundsInMode)) * 0.6 * (1 + 0.15 * Double(i))
            hp = maxHP
            bossNumber = 0
        }
        telegraphDuration = max(2.0, 2.6 - 0.04 * Double(i)) + ctx.settings.tvDelay
        liveDuration = max(2.6, 4.0 - 0.1 * Double(i) - 0.08 * Double(r))
        freezeAt = telegraphDuration + liveDuration
        let u = ctx.unit
        let (top, bottom) = ctx.playArea
        bossSize = clamp(u * (0.42 + (i >= 7 ? 0.08 : 0)), 0.12, 0.36)
        bossAt = CGPoint(x: clamp(0.5, visible.minX, visible.maxX),
                         y: max(bossSize / 2 + 0.02, top - bossSize * 0.2))
        weakR = clamp(u * 0.06 * (i >= 5 ? 1 - 0.05 * CGFloat(i - 4) : 1), 0.02, 0.07)
        // Weak spots within arm's reach of each player; from stage 5 they circle.
        spots = []
        let poses = ctx.poses
        let count = 2 + min(2, max(0, poses.count - 1)) + r / 3 + (i >= 7 ? 1 : 0)
        let orbit = i >= 4 ? u * (0.05 + 0.006 * CGFloat(i - 4)) : 0
        for k in 0..<count {
            let anchor = poses.isEmpty ? nil : poses[k % poses.count]
            let base = anchor?.shoulderMid ?? CGPoint(x: CGFloat.random(in: 0.25...0.75), y: (top + bottom) / 2)
            let a = CGFloat.random(in: (.pi * 1.1)...(.pi * 1.9))  // Upward half circle.
            let d = u * CGFloat.random(in: 0.3...0.45)
            let c = visible.holding(CGPoint(x: clamp(base.x + cos(a) * d / aspect, 0.06, 0.94),
                                            y: clamp(base.y + sin(a) * d, top, bottom - 0.05)))
            spots.append(WeakSpot(center: c, orbit: orbit, spin: Double.random(in: 1.6...2.6) * (Bool.random() ? 1 : -1),
                                  phase: Double.random(in: 0...6), hitBy: nil, hitAt: nil))
        }
        // Slam zones: columns, leaving room to dodge. More of them stage by stage; sliding from stage 7.
        let n = min(3, 1 + r / 2 + i / 4)
        let w = clamp(u * 0.35 / aspect, 0.1, 0.28)
        zones = []
        for _ in 0..<n {
            for _ in 0..<10 {
                let z = CGRect(x: CGFloat.random(in: 0.02...(0.98 - w)), y: top, width: w, height: bottom - top)
                if !zones.contains(where: { $0.insetBy(dx: -0.03, dy: 0).intersects(z) }) {
                    zones.append(z)
                    break
                }
            }
        }
        slides = zones.map { z -> CGFloat in
            guard i >= 6 else { return 0 }
            let step = (0.12 + 0.015 * CGFloat(i - 6)) * ctx.wf
            let fitsRight = z.maxX + step <= 0.98, fitsLeft = z.minX - step >= 0.02
            return fitsRight && fitsLeft ? (Bool.random() ? step : -step) : (fitsRight ? step : (fitsLeft ? -step : 0))
        }
        hurtUntil = 0
        liveT = 0
    }

    private func spotAt(_ s: WeakSpot, _ t: Double) -> CGPoint {
        guard s.orbit > 0 else { return s.center }
        let a = s.spin * t + s.phase
        return CGPoint(x: s.center.x + CGFloat(cos(a)) * s.orbit / aspect, y: s.center.y + CGFloat(sin(a)) * s.orbit)
    }

    func setFreeze(at secondsIntoRound: Double) { freezeAt = secondsIntoRound }

    /// Seconds into the live part when the snapshot was taken (the end, unless skipped early).
    private var freezeLive: Double {
        min(liveDuration, max(0, min(freezeAt, telegraphDuration + liveDuration) - telegraphDuration))
    }

    private func zone(_ k: Int, _ phase: RoundPhase, _ progress: Double) -> CGRect {
        let f: CGFloat
        switch phase {
        case .telegraph: f = 0
        case .live: f = CGFloat(smooth(progress / 0.8))
        // Where the zone had slid to in the photo, not where it would have finished.
        case .frozen: f = CGFloat(smooth(liveDuration > 0 ? freezeLive / liveDuration / 0.8 : 1))
        }
        return zones[k].offsetBy(dx: slides[k] * f, dy: 0)
    }

    func tick(phase: RoundPhase, elapsed: Double, players: [Player]) {
        guard phase == .live else { return }
        liveT = elapsed
        let fists: [Joint] = [.leftWrist, .rightWrist, .leftElbow, .rightElbow]
        let seen = max(0, elapsed - delay)
        for k in spots.indices where spots[k].hitBy == nil {
            let c = spotAt(spots[k], seen)
            for p in players {
                guard let pose = p.pose else { continue }
                if fists.compactMap({ pose[$0] }).contains(where: { hdist($0, c, aspect) <= weakR * 1.4 }) {
                    spots[k].hitBy = p.id
                    spots[k].hitAt = c
                    hp = max(0, hp - 1)
                    hurtUntil = elapsed + 0.4
                    SoundFX.shared.zap()
                    break
                }
            }
        }
    }

    func items(phase: RoundPhase, progress: Double) -> [DrawItem] {
        // The boss charges up its lightning through the live part (all charged at the snap).
        let charge = phase == .live ? progress : (phase == .frozen ? 1 : 0)
        var out: [DrawItem] = [.boss(center: bossAt, size: bossSize, hp: maxHP > 0 ? hp / maxHP : 0, level: bossNumber,
                                     hurt: phase == .live && liveT < hurtUntil, charge: charge, sprite: look.sprite)]
        let t = phase == .live ? progress * liveDuration : (phase == .frozen ? freezeLive : 0)
        for s in spots {
            out.append(.weakPoint(center: s.hitAt ?? spotAt(s, t), radius: weakR, hit: s.hitBy != nil, solid: phase != .telegraph))
        }
        for k in zones.indices {
            let z = zone(k, phase, progress)
            switch phase {
            case .telegraph: out.append(.slam(z, warn: true, alpha: 0.25 + 0.3 * progress, crate: nil))
            case .live: out.append(.slam(z, warn: true, alpha: 0.4 + 0.5 * progress, crate: nil))
            case .frozen: out.append(.slam(z, warn: false, alpha: 1, crate: nil))
            }
        }
        return out
    }

    func judge(poses: [Int: Pose], outlines: [Int: [CGPoint]], players: [Player], settings: GameSettings) -> [Int: RoundResult] {
        let parts = BodyPart.scored(upperBodyOnly: upper)
        let finals = zones.indices.map { zone($0, .frozen, 1) }
        let beaten = hp <= 0
        var out: [Int: RoundResult] = [:]
        for p in players {
            var r = RoundResult()
            let hits = spots.filter { $0.hitBy == p.id }
            r.goodPoints = hits.compactMap(\.hitAt)
            // Up to 3 weak spots at +2, and 4 for dodging the slam (body parts cost a share, like every dodge).
            let punch = min(3, hits.count) * 2
            let punchLine = ScoreLine(Judge.count(min(3, hits.count), "Weak spot hit", "weak spots hit"), punch, symbol: "burst.fill")
            guard let pose = poses[p.id] else {
                r.delta = punch
                r.note = "Not seen"
                r.lines = [.notSeen()] + (punch > 0 ? [punchLine] : [])
                out[p.id] = r
                continue
            }
            let bonk = Judge.partsHit(pose, parts: parts) { pt in finals.contains { $0.contains(pt) } }
            r.streakEligible = true
            r.hitPoints = Judge.points(bonk, pose)
            r.delta = punch + Judge.dodgePoints(bonk, outOf: 4)
            let blast = Judge.Toucher(name: "Lightning", verb: "zapped", art: look.sprite)
            r.lines = (punch > 0 ? [punchLine] : []) + Judge.dodgeLines(Dictionary(uniqueKeysWithValues: bonk.map { ($0, blast) }), outOf: 4, clean: "Dodged the lightning", base: "Lightning dodge")
            r.clean = bonk.isEmpty && !hits.isEmpty
            if beaten {
                r.note = "Boss down!"
            } else if !bonk.isEmpty {
                r.note = "Zapped!"
            } else {
                r.note = hits.isEmpty ? "Dodged!" : "Pow! x\(hits.count)"
            }
            out[p.id] = r
        }
        if beaten && !defeatedThisRound {
            // A tougher boss steps in.
            defeatedThisRound = true
            bossNumber += 1
            maxHP *= 1.4
            hp = maxHP
        }
        return out
    }

    func banner(phase: RoundPhase) -> String {
        switch phase {
        case .telegraph: return bossNumber == 0 ? "The \(look.name) is charging up!" : "\(look.name) boss \(bossNumber + 1)!"
        case .live: return "PUNCH THE WEAK SPOTS!"
        case .frozen: return "ZAP!"
        }
    }
}
