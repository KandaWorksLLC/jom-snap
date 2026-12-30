import CoreGraphics
import Foundation

/// The line around one player's body, in picture coordinates (0...1, top-left origin).
struct BodyOutline {
    var loops: [[CGPoint]]
    /// The body's middle when the line was made. The picture moves on while the line is worked out, so it is
    /// drawn shifted by however far the body has moved since.
    let center: CGPoint

    func shifted(to c: CGPoint) -> [[CGPoint]] {
        let dx = c.x - center.x, dy = c.y - center.y
        return loops.map { $0.map { CGPoint(x: $0.x + dx, y: $0.y + dy) } }
    }
}

/// How sure the phone is that each spot of a (cropped) picture is a person, from Vision's person segmentation.
struct PersonMask {
    let width: Int
    let height: Int
    let values: [UInt8]
    /// The part of the picture the mask covers (0...1).
    let area: CGRect

    func value(at p: CGPoint) -> CGFloat {
        let x = Int((p.x - area.minX) / area.width * CGFloat(width)), y = Int((p.y - area.minY) / area.height * CGFloat(height))
        guard x >= 0, y >= 0, x < width, y < height else { return 0 }
        return CGFloat(values[y * width + x]) / 255
    }
}

/// Turns the "people" mask and the skeletons into one outline per player. Vision's own per-person masks stop
/// at four people, so the shared mask is split here: each spot belongs to the nearest skeleton, spectators'
/// skeletons included. Without a mask (or where it missed a thin arm) the body is built from the skeleton.
enum OutlineMath {
    /// A limb: a line with a thickness, in picture heights (x already scaled by the aspect).
    struct Limb {
        let a: CGPoint
        let b: CGPoint
        let r: CGFloat
    }

    static func limbs(_ pose: Pose, aspect: CGFloat) -> [Limb] {
        func s(_ p: CGPoint) -> CGPoint { CGPoint(x: p.x * aspect, y: p.y) }
        let h = min(pose.height, 1.6)
        var out: [Limb] = []
        func add(_ a: Joint, _ b: Joint, _ r: CGFloat) {
            if let p = pose[a], let q = pose[b] { out.append(Limb(a: s(p), b: s(q), r: r * h)) }
        }
        /// Hands and feet reach on past the last joint.
        func tip(_ a: Joint, _ b: Joint, _ more: CGFloat, _ r: CGFloat) {
            guard let p = pose[a].map(s), let q = pose[b].map(s) else { return }
            out.append(Limb(a: q, b: CGPoint(x: q.x + (q.x - p.x) * more, y: q.y + (q.y - p.y) * more), r: r * h))
        }
        let face = [Joint.nose, .leftEye, .rightEye, .leftEar, .rightEar].compactMap { pose[$0] }.map(s)
        if !face.isEmpty {
            let n = CGFloat(face.count)
            let c = CGPoint(x: face.map(\.x).reduce(0, +) / n, y: face.map(\.y).reduce(0, +) / n)
            out.append(Limb(a: CGPoint(x: c.x, y: c.y - 0.014 * h), b: CGPoint(x: c.x, y: c.y + 0.012 * h), r: 0.062 * h))
            if let neck = pose[.neck] { out.append(Limb(a: c, b: s(neck), r: 0.034 * h)) }
        }
        add(.neck, .leftShoulder, 0.042)
        add(.neck, .rightShoulder, 0.042)
        add(.leftShoulder, .leftElbow, 0.034)
        add(.rightShoulder, .rightElbow, 0.034)
        add(.leftElbow, .leftWrist, 0.027)
        add(.rightElbow, .rightWrist, 0.027)
        tip(.leftElbow, .leftWrist, 0.35, 0.028)
        tip(.rightElbow, .rightWrist, 0.35, 0.028)
        add(.neck, .root, 0.07)
        add(.leftShoulder, .leftHip, 0.05)
        add(.rightShoulder, .rightHip, 0.05)
        add(.leftHip, .rightHip, 0.055)
        add(.leftHip, .leftKnee, 0.05)
        add(.rightHip, .rightKnee, 0.05)
        add(.leftKnee, .leftAnkle, 0.036)
        add(.rightKnee, .rightAnkle, 0.036)
        for a in [Joint.leftAnkle, .rightAnkle] {
            if let p = pose[a].map(s) { out.append(Limb(a: p, b: CGPoint(x: p.x, y: p.y + 0.03 * h), r: 0.036 * h)) }
        }
        return out
    }

    /// Distance to a limb's middle line.
    private static func distance(_ p: CGPoint, _ l: Limb) -> CGFloat {
        let dx = l.b.x - l.a.x, dy = l.b.y - l.a.y
        let len2 = dx * dx + dy * dy
        let t = len2 > 0 ? min(1, max(0, ((p.x - l.a.x) * dx + (p.y - l.a.y) * dy) / len2)) : 0
        let ex = p.x - (l.a.x + t * dx), ey = p.y - (l.a.y + t * dy)
        return (ex * ex + ey * ey).squareRoot()
    }

    /// The part of the picture that holds all these players, with room for hair, hands and clothes.
    static func area(_ poses: [Pose], aspect: CGFloat) -> CGRect {
        var r = CGRect.null
        for p in poses {
            let m = min(p.height, 1.6) * 0.16
            r = r.union(p.bounds.insetBy(dx: -m / aspect, dy: -m))
        }
        return r.intersection(CGRect(x: 0, y: 0, width: 1, height: 1))
    }

    struct Shape {
        var outline: BodyOutline
        /// Evenly spread points inside the body, for the games that judge by the whole body.
        var fill: [CGPoint]
        /// How much of the body the camera's mask saw, 0...1 (0 when it's all built from the skeleton).
        var seen: CGFloat
    }

    /// One shape per player. `others`: the skeletons of people who aren't playing. `detail`: grid squares
    /// across the longer side of a player.
    static func shapes(players: [Int: Pose], others: [Pose], mask: PersonMask?, aspect: CGFloat, detail: Int = 110) -> [Int: Shape] {
        let everyone = players.sorted { $0.key < $1.key }.map { (id: $0.key, limbs: limbs($0.value, aspect: aspect)) }
        let rivals = others.map { limbs($0, aspect: aspect) }
        var out: [Int: Shape] = [:]
        for (me, player) in everyone.enumerated() {
            guard let pose = players[player.id], !player.limbs.isEmpty else { continue }
            let area = self.area([pose], aspect: aspect)
            guard !area.isNull, area.width > 0, area.height > 0 else { continue }
            let cell = max(area.width * aspect, area.height) / CGFloat(detail)
            // One empty square all round, so every line closes even at the picture's edge.
            let w = Int((area.width * aspect / cell).rounded(.up)) + 3, h = Int((area.height / cell).rounded(.up)) + 3
            let x0 = area.minX * aspect - cell, y0 = area.minY - cell
            func spot(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x0 + x * cell, y: y0 + y * cell) }

            // Only people near enough to share this area can take squares away.
            let box = CGRect(x: x0, y: y0, width: CGFloat(w) * cell, height: CGFloat(h) * cell)
            let near = (everyone.enumerated().filter { $0.offset != me }.map(\.element.limbs) + rivals).filter { ls in
                ls.contains { l in CGRect(x: min(l.a.x, l.b.x), y: min(l.a.y, l.b.y), width: abs(l.a.x - l.b.x), height: abs(l.a.y - l.b.y))
                    .insetBy(dx: -0.05, dy: -0.05).intersects(box) }
            }

            var body = [CGFloat](repeating: 0, count: w * h)
            var real = [CGFloat](repeating: 0, count: w * h)
            var bodySquares = 0, seenSquares = 0
            for y in 1..<(h - 1) {
                for x in 1..<(w - 1) {
                    let p = spot(CGFloat(x), CGFloat(y))
                    // Nearest limb, measured from its skin, so a thick chest wins over a thin arm beside it.
                    var gap = CGFloat.infinity, r: CGFloat = 0
                    for l in player.limbs {
                        let d = distance(p, l) - l.r
                        if d < gap { gap = d; r = l.r }
                    }
                    // Loose clothes and hair stick out this far at most; past it is someone else or the sofa.
                    let loose = r * 1.3 + 0.012
                    guard gap < loose + cell else { continue }
                    let taken = near.contains { ls in ls.contains { distance(p, $0) - $0.r < gap } }
                    let i = y * w + x
                    let inside = min(1, max(0, 0.5 - gap / cell))
                    if inside > 0.5 { bodySquares += 1 }
                    // Someone else is nearer to this spot, unless it's well inside this body.
                    if taken && gap > -r * 0.4 { continue }
                    body[i] = inside
                    if let mask {
                        let m = mask.value(at: CGPoint(x: p.x / aspect, y: p.y)) * min(1, max(0, (loose - gap) / cell))
                        if inside > 0.5 && m > 0.5 { seenSquares += 1 }
                        // The core of every limb stays in, for the arms the mask misses.
                        real[i] = max(m, min(1, max(0, 0.5 - (gap + r * 0.45) / cell)))
                    }
                }
            }
            let seen = bodySquares > 0 ? CGFloat(seenSquares) / CGFloat(bodySquares) : 0
            let field = soften(seen > 0.45 ? real : body, w, h)
            let loops = trace(field, w, h).map { $0.map { g -> CGPoint in
                let p = spot(g.x, g.y)
                return CGPoint(x: p.x / aspect, y: p.y)
            } }
            var fill: [CGPoint] = []
            for y in stride(from: 1, to: h - 1, by: 2) {
                for x in stride(from: 1, to: w - 1, by: 2) where field[y * w + x] >= 0.5 {
                    let p = spot(CGFloat(x), CGFloat(y))
                    fill.append(CGPoint(x: p.x / aspect, y: p.y))
                }
            }
            guard !loops.isEmpty else { continue }
            out[player.id] = Shape(outline: BodyOutline(loops: loops, center: pose.center), fill: fill, seen: seen > 0.45 ? seen : 0)
        }
        return out
    }

    /// How much of each spot belongs to the players (0...255), for lifting them out of the room picture. Covers
    /// `area`; spectators, the sofa and the room come out as 0. `size` is the longer side of the result.
    static func cutout(players: [Int: Pose], others: [Pose], mask: PersonMask?, area: CGRect, aspect: CGFloat, size: Int = 480)
        -> (width: Int, height: Int, alpha: [UInt8]) {
        let wide = area.width * aspect, high = area.height
        let long = max(wide, high)
        guard long > 0, !players.isEmpty else { return (0, 0, []) }
        let mine = players.values.flatMap { limbs($0, aspect: aspect) }
        let rivals = others.flatMap { limbs($0, aspect: aspect) }
        func spot(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: area.minX * aspect + x, y: area.minY + y) }

        // Whose spot it is changes slowly, so it is worked out on a coarse grid and blended; the fine edge comes
        // from the mask.
        let cell = long / 120
        let gw = Int((wide / cell).rounded(.up)) + 1, gh = Int((high / cell).rounded(.up)) + 1
        var keep = [CGFloat](repeating: 0, count: gw * gh), body = keep
        for y in 0..<gh {
            for x in 0..<gw {
                let p = spot(CGFloat(x) * cell, CGFloat(y) * cell)
                var gap = CGFloat.infinity, r: CGFloat = 0
                for l in mine {
                    let d = distance(p, l) - l.r
                    if d < gap { gap = d; r = l.r }
                }
                let loose = r * 1.3 + 0.012
                guard gap < loose + cell else { continue }
                // On a player's own body the player always wins: a hole there would show the game world through them.
                if gap > 0, rivals.contains(where: { distance(p, $0) - $0.r < gap }) { continue }
                keep[y * gw + x] = min(1, max(0, (loose - gap) / cell))
                // With a mask only the core of each limb is certain; without one the whole limb is the body.
                body[y * gw + x] = min(1, max(0, 0.5 - (gap + (mask == nil ? 0 : r * 0.45)) / cell))
            }
        }
        func blend(_ g: [CGFloat], _ fx: CGFloat, _ fy: CGFloat) -> CGFloat {
            let x = min(gw - 2, Int(fx)), y = min(gh - 2, Int(fy))
            let tx = fx - CGFloat(x), ty = fy - CGFloat(y), i = y * gw + x
            return (g[i] * (1 - tx) + g[i + 1] * tx) * (1 - ty) + (g[i + gw] * (1 - tx) + g[i + gw + 1] * tx) * ty
        }
        let w = max(2, Int(wide / long * CGFloat(size))), h = max(2, Int(high / long * CGFloat(size)))
        var alpha = [UInt8](repeating: 0, count: w * h)
        guard gw > 1, gh > 1 else { return (w, h, alpha) }
        for y in 0..<h {
            for x in 0..<w {
                let px = (CGFloat(x) + 0.5) / CGFloat(w) * wide, py = (CGFloat(y) + 0.5) / CGFloat(h) * high
                let k = blend(keep, px / cell, py / cell)
                guard k > 0 else { continue }
                var a = blend(body, px / cell, py / cell)
                if let mask {
                    let p = spot(px, py)
                    a = max(a, mask.value(at: CGPoint(x: p.x / aspect, y: p.y)) * k)
                }
                alpha[y * w + x] = UInt8(min(255, max(0, a * 255)))
            }
        }
        return (w, h, alpha)
    }

    /// A light blur, twice: rounds off the grid's corners.
    private static func soften(_ f: [CGFloat], _ w: Int, _ h: Int) -> [CGFloat] {
        var a = f
        for _ in 0..<2 {
            var b = a
            for y in 1..<(h - 1) {
                for x in 1..<(w - 1) {
                    let i = y * w + x
                    b[i] = (a[i] * 4 + (a[i - 1] + a[i + 1] + a[i - w] + a[i + w]) * 2
                            + a[i - w - 1] + a[i - w + 1] + a[i + w - 1] + a[i + w + 1]) / 16
                }
            }
            a = b
        }
        return a
    }

    /// Follows the edge where the field passes a half (marching squares), as closed loops in grid units.
    /// Specks are dropped.
    static func trace(_ f: [CGFloat], _ w: Int, _ h: Int) -> [[CGPoint]] {
        // Every crossing sits on a grid edge: 2 * i for the edge to the right of point i, 2 * i + 1 for the one below.
        var next: [Int: Int] = [:]
        func link(_ a: Int, _ b: Int) { next[a] = b }
        for y in 0..<(h - 1) {
            for x in 0..<(w - 1) {
                let i = y * w + x
                let tl = f[i] >= 0.5, tr = f[i + 1] >= 0.5, bl = f[i + w] >= 0.5, br = f[i + w + 1] >= 0.5
                let top = 2 * i, left = 2 * i + 1, right = 2 * (i + 1) + 1, bottom = 2 * (i + w)
                // The body is always on the same side of the line, so the pieces join end to start.
                switch (tl, tr, br, bl) {
                case (true, false, false, false): link(left, top)
                case (false, true, false, false): link(top, right)
                case (false, false, true, false): link(right, bottom)
                case (false, false, false, true): link(bottom, left)
                case (true, true, false, false): link(left, right)
                case (false, true, true, false): link(top, bottom)
                case (false, false, true, true): link(right, left)
                case (true, false, false, true): link(bottom, top)
                case (false, true, true, true): link(top, left)
                case (true, false, true, true): link(right, top)
                case (true, true, false, true): link(bottom, right)
                case (true, true, true, false): link(left, bottom)
                case (true, false, true, false): link(left, top); link(right, bottom)
                case (false, true, false, true): link(top, right); link(bottom, left)
                default: break
                }
            }
        }
        func point(_ e: Int) -> CGPoint {
            let i = e / 2, x = i % w, y = i / w
            let a = f[i], b = f[e % 2 == 0 ? i + 1 : i + w]
            let t = abs(b - a) > 0.0001 ? (0.5 - a) / (b - a) : 0.5
            return e % 2 == 0 ? CGPoint(x: CGFloat(x) + t, y: CGFloat(y)) : CGPoint(x: CGFloat(x), y: CGFloat(y) + t)
        }
        var loops: [[CGPoint]] = []
        while let start = next.keys.min() {
            var loop: [CGPoint] = [], e = start
            while let n = next.removeValue(forKey: e) {
                loop.append(point(e))
                e = n
            }
            if loop.count >= 24 { loops.append(loop) }
        }
        return loops
    }
}
