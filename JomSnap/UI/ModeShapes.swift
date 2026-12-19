import SwiftUI

/// Draws the shapes of the v1.7 and 1.12 games. `size` is the camera world on screen; positions in items are
/// normalized to it, and sizes are in camera-height units (multiply by size.height). Characters and props are
/// Kenney models (CC0) rendered to PNG; only effects (walls, lasers, glows, gauges) are drawn in code.
struct ModeShape: View {
    let item: DrawItem
    let size: CGSize
    let scale: CGFloat
    let time: Double
    var frozen = false

    private var portrait: Bool { size.height > size.width }
    private func pt(_ p: CGPoint) -> CGPoint { CGPoint(x: p.x * size.width, y: p.y * size.height) }
    private var t: Double { frozen ? 0 : time }

    var body: some View {
        ZStack(alignment: .topLeading) {
            content
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
    }

    @ViewBuilder private var content: some View {
        switch item {
        case let .wall(holes, owners, approach, solid, look):
            WallView(holes: holes, owners: owners, approach: approach, solid: solid, look: look)
        case let .avoid(center, side):
            AvoidMark(time: t)
                .frame(width: side * size.height, height: side * size.height)
                .position(pt(center))
        case let .laser(seg, armed, fire, hue):
            LaserView(seg: seg, armed: armed, fire: fire, hue: hue, time: t)
        case let .blob(center, radius, team, popped, ghost):
            PaintBlob(team: team, popped: popped, ghost: ghost, seed: Int(center.x * 97 + center.y * 31), time: t)
                .frame(width: radius * size.height * (popped ? 3.2 : 2), height: radius * size.height * (popped ? 3.2 : 2))
                .position(pt(center))
        case let .badge(center, radius, team):
            TeamBadge(team: team, scale: scale)
                .frame(width: radius * size.height * 2, height: radius * size.height * 2)
                .position(pt(center))
        case let .bomb(center, radius, fuse, landed, look):
            BombView(fuse: fuse, landed: landed, sprite: (HotItem(rawValue: look) ?? .bomb).sprite, time: t)
                .frame(width: radius * size.height * 2, height: radius * size.height * 2)
                .position(pt(center))
                .animation(frozen ? nil : .spring(response: 0.3, dampingFraction: 0.55), value: center)
        case let .mirrorTarget(points, color, live, label):
            MirrorCard(points: points, color: color, label: label, scale: scale * (live ? 0.85 : 1))
                .position(x: portrait ? size.width / 2 : size.width * 0.84, y: size.height * (portrait ? 0.17 : 0.36))
        case let .shapeTarget(dots, covered, radius, solid, label, token):
            ShapeTargetView(dots: dots, covered: covered, radius: radius, solid: solid, token: token, size: size, time: t)
            if !solid {
                PillBanner(text: label, size: 34 * scale, fill: LinearGradient(colors: ModeKind.teamShape.colors, startPoint: .leading, endPoint: .trailing))
                    .position(x: size.width / 2, y: size.height * (portrait ? 0.2 : 0.3))
            }
        case let .slam(rect, warn, alpha, crate):
            SlamView(warn: warn, crate: crate, time: t, scale: scale)
                .opacity(alpha)
                .frame(width: rect.width * size.width, height: rect.height * size.height)
                .position(x: rect.midX * size.width, y: rect.midY * size.height)
        case let .beatMeter(beat, total, combo):
            // Above "Joooom... SNAP!" along the bottom.
            BeatMeter(beat: beat, total: total, combo: combo, scale: scale)
                .position(x: size.width / 2, y: size.height - 165 * scale)
        case let .boss(center, bossSize, hp, level, hurt, charge, sprite):
            BossView(hp: hp, level: level, hurt: hurt, charge: charge, sprite: sprite, time: t, scale: scale)
                .frame(width: bossSize * size.height, height: bossSize * size.height)
                .position(pt(center))
        case let .weakPoint(center, radius, hit, solid):
            WeakPointView(hit: hit, solid: solid, time: t)
                .frame(width: radius * size.height * 2, height: radius * size.height * 2)
                .position(pt(center))
        case let .band(y, knotX, low, solid, look):
            BandView(y: y, knotX: knotX, low: low, solid: solid, look: look, time: t)
        case let .target(center, radius, color, solid):
            TargetRing(color: PlayerPalette.color(color), solid: solid, time: t)
                .frame(width: radius * size.height * 2, height: radius * size.height * 2)
                .position(pt(center))
        case let .pal(center, radius, sprite, rise, state):
            PalView(sprite: sprite, rise: rise, state: state, time: t)
                .frame(width: radius * size.height * 2.4, height: radius * size.height * 2.4)
                .position(pt(center))
        case let .rocket(center, side, fuel, lo, hi, color, gauge, state, sprite):
            RocketView(fuel: fuel, zoneLo: lo, zoneHi: hi, color: PlayerPalette.color(color), gauge: gauge, state: state,
                       sprite: sprite, time: t, scale: scale)
                .frame(width: side * size.height * 1.6, height: side * size.height * 1.5)
                .position(pt(center))
        default:
            EmptyView()
        }
    }
}

// MARK: - Hole in the Wall

/// The wall's surface for each world: brick, wood planks, ice blocks, stone and metal panels.
enum WallLook: Int {
    case brick, wood, ice, stone, metal

    var colors: [Color] {
        switch self {
        case .brick: return [Color(red: 0.93, green: 0.45, blue: 0.3), Color(red: 0.7, green: 0.27, blue: 0.2)]
        case .wood: return [Color(red: 0.85, green: 0.6, blue: 0.34), Color(red: 0.58, green: 0.36, blue: 0.2)]
        case .ice: return [Color(red: 0.7, green: 0.93, blue: 1.0), Color(red: 0.35, green: 0.65, blue: 0.95)]
        case .stone: return [Color(red: 0.72, green: 0.73, blue: 0.78), Color(red: 0.42, green: 0.44, blue: 0.52)]
        case .metal: return [Color(red: 0.6, green: 0.78, blue: 0.88), Color(red: 0.3, green: 0.36, blue: 0.5)]
        }
    }

    /// Block height (in rows down the wall) and width (as a multiple of the height).
    var rows: CGFloat { [14, 9, 8, 7, 6][rawValue] }
    var widthRatio: CGFloat { [2.2, 6, 1.6, 1.9, 2.4][rawValue] }
}

struct WallView: View {
    let holes: [[Seg]]
    /// Each hole's player slot (-1 = nobody): the hole is outlined in that player's color.
    let owners: [Int]
    let approach: Double
    let solid: Bool
    let look: Int

    private func color(_ hole: Int) -> Color {
        hole < owners.count && owners[hole] >= 0 ? PlayerPalette.color(owners[hole]) : .white
    }

    var body: some View {
        let wall = WallLook(rawValue: look) ?? .brick
        Canvas { ctx, sz in
            func p(_ q: CGPoint) -> CGPoint { CGPoint(x: q.x * sz.width, y: q.y * sz.height) }
            /// Every capsule of every hole, with its width and its hole's number.
            func holePath() -> [(Path, CGFloat, Int)] {
                holes.enumerated().flatMap { k, segs in
                    segs.map { s in
                        var path = Path()
                        path.move(to: p(s.a))
                        path.addLine(to: p(s.b == s.a ? CGPoint(x: s.a.x + 0.0001, y: s.a.y) : s.b))
                        return (path, s.r * 2 * sz.height, k)
                    }
                }
            }
            // Where to stand: a ghost of each cut-out at its real position, in its player's color.
            ctx.drawLayer { layer in
                layer.opacity = solid ? 0.3 : 0.6
                for (path, w, k) in holePath() {
                    layer.stroke(path, with: .color(color(k)), style: StrokeStyle(lineWidth: w, lineCap: .round, lineJoin: .round))
                }
            }
            guard solid else { return }
            // The wall rushes in from far away, growing to full size at the snapshot.
            let s = 0.3 + 0.7 * CGFloat(approach)
            ctx.drawLayer { layer in
                layer.translateBy(x: sz.width / 2, y: sz.height / 2)
                layer.scaleBy(x: s, y: s)
                layer.translateBy(x: -sz.width / 2, y: -sz.height / 2)
                layer.opacity = 0.55 + 0.4 * approach
                let full = CGRect(origin: .zero, size: sz)
                layer.fill(Path(full), with: .linearGradient(Gradient(colors: wall.colors), startPoint: .zero, endPoint: CGPoint(x: 0, y: sz.height)))
                // Blocks: bricks, planks, ice, stones or panels.
                let bh = sz.height / wall.rows, bw = bh * wall.widthRatio
                var mortar = Path()
                var row = 0
                var y: CGFloat = 0
                while y < sz.height {
                    mortar.move(to: CGPoint(x: 0, y: y))
                    mortar.addLine(to: CGPoint(x: sz.width, y: y))
                    var x: CGFloat = row % 2 == 0 ? 0 : bw / 2
                    while x < sz.width {
                        mortar.move(to: CGPoint(x: x, y: y))
                        mortar.addLine(to: CGPoint(x: x, y: y + bh))
                        if wall == .metal {
                            // Rivets in the panel corners.
                            for (dx, dy) in [(0.12, 0.18), (0.88, 0.18), (0.12, 0.82), (0.88, 0.82)] {
                                let r = bh * 0.05
                                mortar.addEllipse(in: CGRect(x: x + bw * dx - r, y: y + bh * dy - r, width: 2 * r, height: 2 * r))
                            }
                        }
                        x += bw
                    }
                    if wall == .ice {
                        // A shine across each row of ice.
                        layer.fill(Path(CGRect(x: 0, y: y + bh * 0.12, width: sz.width, height: bh * 0.12)), with: .color(Color.white.opacity(0.25)))
                    }
                    y += bh
                    row += 1
                }
                layer.stroke(mortar, with: .color(Color.white.opacity(0.35)), lineWidth: max(1, bh * 0.07))
                // A rim in its player's color around each hole: the cut below leaves only the rim.
                let rim = max(6, sz.height * 0.018)
                for (path, w, k) in holePath() {
                    layer.stroke(path, with: .color(color(k)), style: StrokeStyle(lineWidth: w + 2 * rim, lineCap: .round, lineJoin: .round))
                }
                // Cut the holes out.
                layer.blendMode = .destinationOut
                for (path, w, _) in holePath() {
                    layer.stroke(path, with: .color(.black), style: StrokeStyle(lineWidth: w, lineCap: .round, lineJoin: .round))
                }
                layer.blendMode = .normal
                layer.stroke(Path(full), with: .color(.white), lineWidth: 10)
            }
        }
        .allowsHitTesting(false)
    }
}

// MARK: - Laser Grid

/// A laser (Laser Grid). Until the snap only its two emitters, at the edges of the screen, and a dotted line
/// between them show; the beam fires on SNAP! (Kelvin, 2026-12-11: "only the two ends of the laser shooter and
/// dotted lines when it is Joooom"). A blinking laser's line fades while it's off: off at the snap, it can't zap.
struct LaserView: View {
    let seg: Seg
    let armed: Bool
    let fire: Bool
    let hue: Int
    let time: Double
    @Environment(\.visibleWorld) private var visible

    /// Each world's laser color: neon pink, vault gold, jungle green, ice blue, lava orange.
    static let colors: [Color] = [Color(red: 1, green: 0.15, blue: 0.35), Color(red: 1, green: 0.78, blue: 0.1),
                                  Color(red: 0.2, green: 1, blue: 0.35), Color(red: 0.25, green: 0.85, blue: 1),
                                  Color(red: 1, green: 0.45, blue: 0.05)]

    var body: some View {
        Canvas { ctx, sz in
            let w = max(3, seg.r * 2 * sz.height)
            let c = Self.colors[max(0, hue) % Self.colors.count]
            // The emitters sit just inside the visible edges, so a cropped screen still shows both.
            let pod = max(34, w * 4.5)
            let box = CGRect(x: visible.minX * sz.width, y: visible.minY * sz.height,
                             width: visible.width * sz.width, height: visible.height * sz.height).insetBy(dx: pod * 0.45, dy: pod * 0.45)
            let a = CGPoint(x: seg.a.x * sz.width, y: seg.a.y * sz.height), b = CGPoint(x: seg.b.x * sz.width, y: seg.b.y * sz.height)
            guard let (p, q) = Self.clip(a, b, to: box) else { return }
            var line = Path()
            line.move(to: p)
            line.addLine(to: q)
            if fire {
                let flicker = 0.85 + 0.15 * sin(time * 40)
                ctx.stroke(line, with: .color(c.opacity(0.35 * flicker)), style: StrokeStyle(lineWidth: w * 4, lineCap: .round))
                ctx.stroke(line, with: .color(c), style: StrokeStyle(lineWidth: w, lineCap: .round))
                ctx.stroke(line, with: .color(.white), style: StrokeStyle(lineWidth: w * 0.35, lineCap: .round))
            } else {
                ctx.stroke(line, with: .color(c.opacity(armed ? 0.95 : 0.35)),
                           style: StrokeStyle(lineWidth: max(3, w * 0.5), lineCap: .round, dash: [w * 1.3, w * 1.5], dashPhase: CGFloat(time * 50)))
            }
            let d = CGPoint(x: q.x - p.x, y: q.y - p.y)
            let angle = atan2(d.y, d.x)
            emitter(&ctx, at: p, angle: angle, pod: pod, color: c)
            emitter(&ctx, at: q, angle: angle + .pi, pod: pod, color: c)
        }
        .allowsHitTesting(false)
    }

    /// A laser emitter: a dark pod pointing along the line, with a glowing lens (brightest while firing).
    private func emitter(_ ctx: inout GraphicsContext, at pt: CGPoint, angle: CGFloat, pod: CGFloat, color: Color) {
        var g = ctx
        g.translateBy(x: pt.x, y: pt.y)
        g.rotate(by: .radians(Double(angle)))
        let body = CGRect(x: -pod * 0.75, y: -pod * 0.3, width: pod, height: pod * 0.6)
        g.fill(Path(roundedRect: body, cornerRadius: pod * 0.18),
               with: .linearGradient(Gradient(colors: [Color(red: 0.36, green: 0.39, blue: 0.5), Color(red: 0.12, green: 0.13, blue: 0.2)]),
                                     startPoint: CGPoint(x: 0, y: -pod * 0.3), endPoint: CGPoint(x: 0, y: pod * 0.3)))
        g.stroke(Path(roundedRect: body, cornerRadius: pod * 0.18), with: .color(.white), lineWidth: max(1.5, pod * 0.05))
        let pulse = fire ? 1 : (armed ? 0.75 + 0.25 * sin(time * 8) : 0.45)
        let glow = pod * (fire ? 0.9 : 0.5)
        g.fill(Path(ellipseIn: CGRect(x: pod * 0.25 - glow / 2, y: -glow / 2, width: glow, height: glow)), with: .color(color.opacity(0.45 * pulse)))
        let lens = pod * 0.3
        g.fill(Path(ellipseIn: CGRect(x: pod * 0.25 - lens / 2, y: -lens / 2, width: lens, height: lens)), with: .color(color.opacity(pulse)))
        g.fill(Path(ellipseIn: CGRect(x: pod * 0.25 - lens * 0.2, y: -lens * 0.3, width: lens * 0.3, height: lens * 0.3)), with: .color(.white.opacity(0.8)))
    }

    /// The part of the line through a and b (extended) inside `r`, or nil when it misses (Liang-Barsky).
    static func clip(_ a: CGPoint, _ b: CGPoint, to r: CGRect) -> (CGPoint, CGPoint)? {
        let dx = b.x - a.x, dy = b.y - a.y
        var t0 = -CGFloat.infinity, t1 = CGFloat.infinity
        for (pv, qv) in [(-dx, a.x - r.minX), (dx, r.maxX - a.x), (-dy, a.y - r.minY), (dy, r.maxY - a.y)] {
            if pv == 0 {
                if qv < 0 { return nil }
            } else {
                let t = qv / pv
                if pv < 0 { t0 = max(t0, t) } else { t1 = min(t1, t) }
            }
        }
        guard t0 < t1, t0.isFinite, t1.isFinite else { return nil }
        return (CGPoint(x: a.x + t0 * dx, y: a.y + t0 * dy), CGPoint(x: a.x + t1 * dx, y: a.y + t1 * dy))
    }
}

// MARK: - Paint Splat

/// A falling paint ball (Kenney Minigolf balls, and a Pirate cannon ball for black ink), or the splat it leaves
/// when popped (Kenney Splat Pack, tinted).
struct PaintBlob: View {
    let team: Int
    let popped: Bool
    let ghost: Bool
    let seed: Int
    let time: Double

    private var color: Color { team < 0 ? PaintSplatMode.inkColor : PaintSplatMode.teamColors[team % 2] }
    private var ball: String { team < 0 ? PaintSplatMode.inkArt : PaintSplatMode.ballArt[team % 2] }

    var body: some View {
        GeometryReader { g in
            let s = min(g.size.width, g.size.height)
            ZStack {
                if popped {
                    Image("Splat\(abs(seed) % 4)")
                        .resizable()
                        .renderingMode(.template)
                        .interpolation(.high)
                        .scaledToFit()
                        .foregroundStyle(color.opacity(0.9))
                        .rotationEffect(.degrees(Double(abs(seed) % 360)))
                } else {
                    Image(ball)
                        .resizable()
                        .interpolation(.high)
                        .scaledToFit()
                        .frame(width: s, height: s)
                        .scaleEffect(x: 1 + 0.04 * sin(time * 8), y: 1 - 0.04 * sin(time * 8))
                        .opacity(ghost ? 0.5 : 1)
                        .overlay(Circle().stroke(Color.white, style: StrokeStyle(lineWidth: s * 0.05, dash: [s * 0.12, s * 0.08])).opacity(ghost ? 1 : 0))
                }
            }
            .frame(width: g.size.width, height: g.size.height)
        }
    }
}

/// The color a player pops, floating over their head.
struct TeamBadge: View {
    let team: Int
    let scale: CGFloat

    var body: some View {
        GeometryReader { g in
            let s = min(g.size.width, g.size.height)
            ZStack {
                Circle().fill(PaintSplatMode.teamColors[max(0, team) % 2])
                Circle().stroke(Color.white, lineWidth: max(2, s * 0.12))
                Image(systemName: "paintbrush.pointed.fill")
                    .font(.system(size: s * 0.45, weight: .black))
                    .foregroundStyle(.white)
            }
            .frame(width: s, height: s)
            .shadow(color: Theme.navy.opacity(0.4), radius: 0, x: 0, y: s * 0.06)
        }
    }
}

// MARK: - Hot Potato

/// The hot item (a rendered Kenney model), its blast zone, and a fuse spark that shrinks as time runs out.
struct BombView: View {
    let fuse: Double
    let landed: Bool
    let sprite: String
    let time: Double

    var body: some View {
        GeometryReader { g in
            let s = min(g.size.width, g.size.height)
            let danger = 1 - fuse
            ZStack {
                // Danger zone.
                Circle().fill(Color.red.opacity(landed ? 0.22 + 0.15 * danger : 0.1))
                Circle().stroke(Color.red, style: StrokeStyle(lineWidth: s * 0.03, dash: [s * 0.08, s * 0.05], dashPhase: CGFloat(time * 30)))
                ZStack {
                    Image(sprite)
                        .resizable()
                        .interpolation(.high)
                        .scaledToFit()
                        .frame(width: s * 0.55, height: s * 0.55)
                        .shadow(color: Color.orange.opacity(0.4 + 0.4 * danger), radius: s * 0.06)
                    // The fuse spark: higher while there's lots of fuse left.
                    Circle().fill(Theme.sun).frame(width: s * 0.09, height: s * 0.09)
                        .shadow(color: .orange, radius: s * 0.05)
                        .scaleEffect(1 + 0.3 * sin(time * 25))
                        .offset(x: s * 0.14, y: -s * (0.22 + 0.12 * fuse))
                }
                .scaleEffect(1 + 0.08 * danger * sin(time * (10 + 20 * danger)))
            }
            .frame(width: g.size.width, height: g.size.height)
        }
    }
}

// MARK: - Mirror Me

struct MirrorCard: View {
    let points: [Joint: CGPoint]
    let color: Int
    let label: String
    let scale: CGFloat

    var body: some View {
        let d = 230 * scale
        let tint = color >= 0 ? PlayerPalette.color(color) : Theme.coral
        VStack(spacing: 8 * scale) {
            ZStack {
                if points.isEmpty {
                    // Copy it from memory.
                    Text("?")
                        .font(Theme.font(150 * scale, .black))
                        .foregroundStyle(tint)
                } else {
                    Canvas { ctx, sz in
                        let inset = sz.width * 0.12
                        func p(_ q: CGPoint) -> CGPoint { CGPoint(x: inset + q.x * (sz.width - 2 * inset), y: inset + q.y * (sz.height - 2 * inset)) }
                        for (a, b) in Joint.bones {
                            guard let pa = points[a], let pb = points[b] else { continue }
                            var path = Path()
                            path.move(to: p(pa))
                            path.addLine(to: p(pb))
                            ctx.stroke(path, with: .color(tint), style: StrokeStyle(lineWidth: sz.width * 0.06, lineCap: .round))
                        }
                        if let n = points[.nose] {
                            let r = sz.width * 0.08
                            ctx.fill(Path(ellipseIn: CGRect(x: p(n).x - r, y: p(n).y - r, width: 2 * r, height: 2 * r)), with: .color(tint))
                        }
                    }
                }
            }
            .frame(width: d, height: d)
            .background(RoundedRectangle(cornerRadius: 24 * scale).fill(Color.white))
            .overlay(RoundedRectangle(cornerRadius: 24 * scale).stroke(tint, lineWidth: 6 * scale))
            if !label.isEmpty {
                Text(label)
                    .font(Theme.font(24 * scale, .black))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16 * scale).padding(.vertical, 6 * scale)
                    .background(Capsule().fill(tint))
                    .outlined(Theme.navy.opacity(0.4), width: 1.5)
                    .fixedSize()
            }
        }
        .shadow(color: Theme.navy.opacity(0.4), radius: 0, x: 0, y: 6 * scale)
    }
}

// MARK: - Team Shape

/// The tokens to cover (rendered Kenney coins, gems, stars, hearts or chests). Covered ones glow green.
struct ShapeTargetView: View {
    let dots: [CGPoint]
    let covered: [Bool]
    let radius: CGFloat
    let solid: Bool
    let token: String
    let size: CGSize
    let time: Double

    var body: some View {
        let r = radius * size.height
        ZStack(alignment: .topLeading) {
            ForEach(dots.indices, id: \.self) { i in
                let on = i < covered.count && covered[i]
                ZStack {
                    if on {
                        Circle().fill(Theme.mint.opacity(0.55)).scaleEffect(1.5)
                    }
                    Image(token)
                        .resizable()
                        .interpolation(.high)
                        .scaledToFit()
                        .opacity(solid ? 1 : 0.55)
                        .scaleEffect(solid && !on ? 1 + 0.1 * CGFloat(sin(time * 6 + Double(i) * 0.5)) : 1)
                }
                .frame(width: r * 2.2, height: r * 2.2)
                .position(x: dots[i].x * size.width, y: dots[i].y * size.height)
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .allowsHitTesting(false)
    }
}

// MARK: - Rhythm Dodge and Boss Battle slams

/// A slam. Rhythm Dodge drops a stack of crates (rendered Kenney models) into the lane; Boss Battle's are the
/// boss's energy blasts. While it's a warning, the lane flashes and the first crate wobbles at the top.
struct SlamView: View {
    let warn: Bool
    let crate: String?
    let time: Double
    let scale: CGFloat

    private var color: Color { crate == nil ? Color(red: 0.7, green: 0.35, blue: 1) : Color(red: 1, green: 0.3, blue: 0.45) }

    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height
            let shape = RoundedRectangle(cornerRadius: 22 * scale)
            ZStack(alignment: .top) {
                if warn {
                    shape.fill(color.opacity(0.22))
                    shape.stroke(color, style: StrokeStyle(lineWidth: 6 * scale, dash: [18 * scale, 12 * scale], dashPhase: CGFloat(time * 80)))
                    if let crate {
                        Image(crate)
                            .resizable()
                            .interpolation(.high)
                            .scaledToFit()
                            .frame(width: w * 0.8, height: w * 0.8)
                            .rotationEffect(.degrees(6 * sin(time * 20)))
                            .padding(.top, 6 * scale)
                    } else {
                        // Boss Battle: a storm cloud over the zone, crackling, where the lightning will strike.
                        Image(systemName: "cloud.bolt.fill")
                            .font(.system(size: 64 * scale, weight: .black))
                            .foregroundStyle(.white, Theme.sun)
                            .shadow(color: JomSnapLayer.electric, radius: 12 * scale)
                            .opacity(Int(time * 7) % 5 == 0 ? 0.55 : 1)
                            .padding(.top, 10 * scale)
                        Image(systemName: "bolt.fill")
                            .font(.system(size: 40 * scale, weight: .black))
                            .foregroundStyle(Theme.sun)
                            .opacity(0.5 + 0.5 * sin(time * 12))
                            .frame(maxHeight: .infinity)
                    }
                } else if let crate {
                    // Crates stacked down the whole lane.
                    let side = w * 0.96
                    let n = max(1, Int(ceil(h / side)))
                    VStack(spacing: 0) {
                        ForEach(0..<n, id: \.self) { _ in
                            Image(crate)
                                .resizable()
                                .interpolation(.high)
                                .scaledToFit()
                                .frame(width: side, height: side)
                        }
                    }
                    .frame(width: w, height: h, alignment: .bottom)
                    .clipped()
                } else {
                    shape.fill(LinearGradient(colors: [color, color.opacity(0.7)], startPoint: .top, endPoint: .bottom))
                    shape.stroke(Color.white, lineWidth: 8 * scale)
                    Image(systemName: "bolt.fill")
                        .font(.system(size: 60 * scale, weight: .black))
                        .foregroundStyle(.white)
                        .frame(maxHeight: .infinity)
                }
            }
            .frame(width: w, height: h)
        }
    }
}

struct BeatMeter: View {
    let beat: Int
    let total: Int
    let combo: Int
    let scale: CGFloat

    var body: some View {
        HStack(spacing: 10 * scale) {
            ForEach(0..<total, id: \.self) { i in
                Circle()
                    .fill(i < beat ? Theme.sun : Color.white.opacity(0.35))
                    .frame(width: 22 * scale, height: 22 * scale)
                    .overlay(Circle().stroke(Color.white, lineWidth: 3 * scale))
                    .scaleEffect(i == beat - 1 ? 1.35 : 1)
            }
            if combo >= 2 {
                Text("Combo x\(combo)")
                    .font(Theme.font(24 * scale, .black))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14 * scale).padding(.vertical, 4 * scale)
                    .background(Capsule().fill(Theme.party))
            }
        }
        .padding(.horizontal, 18 * scale).padding(.vertical, 10 * scale)
        .background(Capsule().fill(Theme.navy.opacity(0.7)))
    }
}

// MARK: - Boss Battle

/// The boss (a rendered Kenney character) with its health bar. It charges up its lightning through the round:
/// an electric glow and sparks around it grow towards the snap, and it rises and swells a little.
struct BossView: View {
    let hp: Double
    let level: Int
    let hurt: Bool
    let charge: Double
    let sprite: String
    let time: Double
    let scale: CGFloat

    var body: some View {
        GeometryReader { g in
            let s = min(g.size.width, g.size.height)
            VStack(spacing: s * 0.05) {
                // Health bar.
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.navy.opacity(0.8))
                    Capsule().fill(LinearGradient(colors: [Theme.coral, Theme.sun], startPoint: .leading, endPoint: .trailing))
                        .frame(width: max(0, s * 1.4 * hp))
                    Text("BOSS \(level + 1)")
                        .font(Theme.font(max(10, s * 0.09), .black)).foregroundStyle(.white)
                        .padding(.leading, s * 0.05)
                }
                .frame(width: s * 1.4, height: s * 0.14)
                .overlay(Capsule().stroke(Color.white, lineWidth: max(2, s * 0.02)))
                ZStack {
                    BossSparks(charge: charge, time: time)
                        .frame(width: s * 1.5, height: s * 1.25)
                    Image(sprite)
                        .resizable()
                        .interpolation(.high)
                        .scaledToFit()
                        .frame(width: s * 0.95, height: s * 0.85)
                        // Each boss after the first is bigger and redder.
                        .scaleEffect(1 + 0.08 * CGFloat(min(level, 3)))
                        .colorMultiply(hurt ? Color(red: 1, green: 0.45, blue: 0.45) : (level > 0 ? Color(red: 1, green: 0.85, blue: 0.85) : .white))
                        .shadow(color: JomSnapLayer.electric.opacity(0.9 * charge), radius: s * 0.08 * CGFloat(charge))
                        .rotationEffect(.degrees(hurt ? 8 * sin(time * 50) : 2 * sin(time * 2) + 3 * charge * sin(time * 31)))
                        .scaleEffect(1 + 0.06 * CGFloat(charge))
                        .offset(y: CGFloat(sin(time * 2.5)) * s * 0.03 - s * 0.04 * CGFloat(charge))
                        .shadow(color: Theme.navy.opacity(0.4), radius: 0, x: 0, y: s * 0.03)
                }
            }
            .frame(width: g.size.width, height: g.size.height)
        }
    }
}

/// The boss's electric glow and sparks while it charges up: more of them, and brighter, as `charge` goes from 0
/// to 1. Each spark is a little zigzag that jumps to a new place several times a second.
struct BossSparks: View {
    let charge: Double
    let time: Double

    var body: some View {
        Canvas { ctx, sz in
            let c = CGPoint(x: sz.width / 2, y: sz.height / 2)
            let r = min(sz.width, sz.height) / 2
            let electric = JomSnapLayer.electric
            let pulse = 0.85 + 0.15 * sin(time * 9)
            let glow = (0.18 + 0.5 * charge) * pulse
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r * 0.9, width: 2 * r, height: 1.8 * r)),
                     with: .radialGradient(Gradient(colors: [electric.opacity(glow), Color(red: 0.6, green: 0.4, blue: 1).opacity(glow * 0.5), .clear]),
                                           center: c, startRadius: r * 0.2, endRadius: r))
            let count = 2 + Int(charge * 7)
            let frame = Int(time * 12)
            for k in 0..<count {
                // A new spot for every spark about 12 times a second.
                var seed = UInt64(truncatingIfNeeded: frame &* 977 &+ k &* 131)
                func rnd() -> CGFloat {
                    seed = seed &* 6364136223846793005 &+ 1442695040888963407
                    return CGFloat((seed >> 33) % 10000) / 10000
                }
                let a = rnd() * 2 * .pi
                let d0 = r * (0.55 + 0.25 * rnd()), d1 = d0 + r * (0.2 + 0.2 * CGFloat(charge))
                var path = Path()
                path.move(to: CGPoint(x: c.x + cos(a) * d0, y: c.y + sin(a) * d0 * 0.9))
                for j in 1...3 {
                    let f = CGFloat(j) / 3
                    let d = d0 + (d1 - d0) * f
                    let wiggle = (rnd() - 0.5) * 0.5
                    path.addLine(to: CGPoint(x: c.x + cos(a + wiggle * 0.4) * d, y: c.y + sin(a + wiggle * 0.4) * d * 0.9))
                }
                let w = max(1.5, r * 0.025)
                ctx.stroke(path, with: .color(electric.opacity(0.6)), style: StrokeStyle(lineWidth: w * 3, lineCap: .round, lineJoin: .round))
                ctx.stroke(path, with: .color(.white), style: StrokeStyle(lineWidth: w, lineCap: .round, lineJoin: .round))
            }
        }
        .allowsHitTesting(false)
    }
}

/// A weak spot to punch: a Kenney Blaster target.
struct WeakPointView: View {
    let hit: Bool
    let solid: Bool
    let time: Double

    var body: some View {
        GeometryReader { g in
            let s = min(g.size.width, g.size.height)
            ZStack {
                if hit {
                    StarShape().fill(Theme.sun).frame(width: s * 1.6, height: s * 1.6)
                    Text("POW!").font(Theme.font(s * 0.4, .black)).foregroundStyle(Theme.navy).fixedSize()
                } else {
                    Circle().fill(Color(red: 0.4, green: 1, blue: 0.9).opacity(solid ? 0.35 : 0.15)).scaleEffect(1.5 + 0.2 * sin(time * 6))
                    Image("ItemTarget")
                        .resizable()
                        .interpolation(.high)
                        .scaledToFit()
                        .frame(width: s * 1.15, height: s * 1.15)
                        .opacity(solid ? 1 : 0.5)
                }
            }
            .frame(width: g.size.width, height: g.size.height)
        }
    }
}

// MARK: - Rubber Band Jump

/// The band, held at each end by a kid (rendered Kenney characters), in each world's colors.
struct BandView: View {
    let y: CGFloat
    let knotX: CGFloat
    let low: Bool
    let solid: Bool
    let look: Int
    let time: Double

    private static let palettes: [[Color]] = [
        [Theme.coral, Theme.sun, Theme.mint, Color(red: 0.35, green: 0.6, blue: 1)],
        [Color(red: 0.95, green: 0.55, blue: 0.2), Color(red: 0.75, green: 0.9, blue: 0.3), Theme.sun],
        [Color(red: 0.2, green: 0.8, blue: 0.95), Color(red: 1, green: 0.85, blue: 0.5), Theme.coral],
        [Color(red: 1, green: 0.55, blue: 0.25), Color(red: 0.6, green: 0.35, blue: 0.9), Theme.sun],
        [Color(red: 0.55, green: 0.45, blue: 1), Theme.mint, Color(red: 0.3, green: 0.8, blue: 1)],
    ]

    var body: some View {
        GeometryReader { g in
            let sz = g.size
            let yy = y * sz.height
            let kid = sz.height * 0.32
            ZStack(alignment: .topLeading) {
                Canvas { ctx, sz in
                    let kx = knotX * sz.width
                    // The band dips a little where the knot is, like a stretched rubber band.
                    var path = Path()
                    path.move(to: CGPoint(x: 0, y: yy))
                    path.addQuadCurve(to: CGPoint(x: sz.width, y: yy), control: CGPoint(x: kx, y: yy + (solid ? 18 : 6)))
                    let colors = Self.palettes[max(0, look) % Self.palettes.count]
                    let w = sz.height * 0.018
                    ctx.stroke(path, with: .color(.white), style: StrokeStyle(lineWidth: w * 1.8, lineCap: .round))
                    ctx.stroke(path, with: .linearGradient(Gradient(colors: colors + colors), startPoint: .zero, endPoint: CGPoint(x: sz.width, y: 0)),
                               style: StrokeStyle(lineWidth: w, lineCap: .round, dash: solid ? [] : [w * 2, w * 1.5]))
                    if solid {
                        let r = w * 2.2
                        ctx.fill(Path(ellipseIn: CGRect(x: kx - r, y: yy + 6 - r, width: 2 * r, height: 2 * r)), with: .color(Theme.coral))
                        ctx.stroke(Path(ellipseIn: CGRect(x: kx - r, y: yy + 6 - r, width: 2 * r, height: 2 * r)), with: .color(.white), lineWidth: w * 0.4)
                    }
                    let label = ctx.resolve(Text(low ? "▲ JUMP ▲" : "▼ DUCK ▼").font(.system(size: sz.height * 0.04, weight: .black, design: .rounded)).foregroundColor(.white))
                    ctx.draw(label, at: CGPoint(x: sz.width * 0.2, y: low ? yy - sz.height * 0.05 : yy + sz.height * 0.05))
                }
                // The two kids holding the band, hands at band height.
                holder("KidA", side: kid).position(x: kid * 0.3, y: yy + kid * 0.25)
                holder("KidB", side: kid).position(x: sz.width - kid * 0.3, y: yy + kid * 0.25)
            }
            .frame(width: sz.width, height: sz.height)
        }
        .allowsHitTesting(false)
    }

    private func holder(_ name: String, side: CGFloat) -> some View {
        Image(name)
            .resizable()
            .interpolation(.high)
            .scaledToFit()
            .frame(width: side, height: side)
            .offset(y: solid ? CGFloat(sin(time * 6)) * side * 0.02 : 0)
            .opacity(solid ? 1 : 0.7)
    }
}

// MARK: - Super Save

/// Where a ball is about to land: a ring in the keeper's color.
struct TargetRing: View {
    let color: Color
    let solid: Bool
    let time: Double

    var body: some View {
        GeometryReader { g in
            let s = min(g.size.width, g.size.height)
            ZStack {
                Circle().fill(color.opacity(solid ? 0.25 : 0.12))
                Circle().stroke(color, style: StrokeStyle(lineWidth: s * 0.09, dash: solid ? [] : [s * 0.14, s * 0.1]))
                Circle().stroke(Color.white, lineWidth: s * 0.03).padding(s * 0.09)
                Image(systemName: "hand.raised.fill")
                    .font(.system(size: s * 0.38, weight: .black))
                    .foregroundStyle(.white)
                    .shadow(color: Theme.navy.opacity(0.5), radius: 0, x: 0, y: s * 0.02)
            }
            .frame(width: s, height: s)
            .scaleEffect(solid ? 1 + 0.06 * CGFloat(sin(time * 9)) : 1)
        }
    }
}

// MARK: - Pop-Up Pals

/// A pal popping out of its hole (a rendered Kenney model). Bopped pals squash; spiky ones flash red.
struct PalView: View {
    let sprite: String
    let rise: Double
    let state: Int
    let time: Double

    var body: some View {
        GeometryReader { g in
            let s = min(g.size.width, g.size.height)
            ZStack(alignment: .bottom) {
                // The hole.
                Ellipse().fill(Color(red: 0.25, green: 0.16, blue: 0.1).opacity(0.85))
                    .frame(width: s * 0.86, height: s * 0.26)
                    .overlay(Ellipse().stroke(Color(red: 0.5, green: 0.33, blue: 0.2), lineWidth: s * 0.04))
                    .offset(y: -s * 0.02)
                // The pal, rising out of it.
                Image(sprite)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(width: s * 0.78, height: s * 0.78)
                    .scaleEffect(x: state == 0 ? 1 : 1.2, y: state == 0 ? 1 : 0.7, anchor: .bottom)
                    .colorMultiply(state == 2 ? Color(red: 1, green: 0.45, blue: 0.45) : .white)
                    .offset(y: -s * 0.12 + s * 0.7 * CGFloat(1 - rise))
                    .frame(width: s, height: s * 0.9, alignment: .bottom)
                    .clipped()
                    .offset(y: -s * 0.1)
            }
            .frame(width: s, height: s)
        }
    }
}

// MARK: - Rocket Pump

/// A player's rocket (Kenney Space Kit parts, rendered) with its fuel gauge and green zone beside it. At the
/// snapshot a rocket in the zone lifts off; an overfilled one wobbles.
struct RocketView: View {
    let fuel: Double
    let zoneLo: Double
    let zoneHi: Double
    let color: Color
    let gauge: Bool
    let state: Int
    let sprite: String
    let time: Double
    let scale: CGFloat

    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height
            let barW = w * 0.2, barH = h * 0.9
            HStack(alignment: .bottom, spacing: w * 0.06) {
                ZStack(alignment: .bottom) {
                    // Exhaust: bigger with more fuel, huge on lift-off.
                    Image(systemName: "flame.fill")
                        .font(.system(size: h * (state == 1 ? 0.4 : 0.12 + 0.18 * min(1, fuel)), weight: .black))
                        .foregroundStyle(LinearGradient(colors: [Theme.sun, .orange, .red], startPoint: .top, endPoint: .bottom))
                        .rotationEffect(.degrees(180))
                        .opacity(fuel > 0.02 || state == 1 ? 1 : 0)
                        .offset(y: h * 0.12)
                    Image(sprite)
                        .resizable()
                        .interpolation(.high)
                        .scaledToFit()
                        .frame(height: h * 0.85)
                        .rotationEffect(.degrees(state == 2 ? 12 * sin(time * 30) : 1.5 * sin(time * 20) * min(1, fuel)))
                }
                .offset(y: state == 1 ? -h * 0.35 : 0)
                if gauge {
                    ZStack(alignment: .bottom) {
                        Capsule().fill(Theme.navy.opacity(0.7))
                        // The green zone.
                        Rectangle().fill(Theme.mint.opacity(0.85))
                            .frame(height: barH * CGFloat(max(0, zoneHi - zoneLo)))
                            .offset(y: -barH * CGFloat(max(0, zoneLo)))
                        // The fuel level, in the player's color.
                        Rectangle().fill(color)
                            .frame(height: max(2, barH * 0.025))
                            .offset(y: -barH * CGFloat(min(1, max(0, fuel))))
                        Capsule().fill(color.opacity(0.45))
                            .frame(height: barH * CGFloat(min(1, max(0, fuel))))
                    }
                    .frame(width: barW, height: barH)
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(Color.white, lineWidth: max(2, 3 * scale)))
                } else {
                    // Blind finish: the gauge is hidden.
                    Capsule().fill(Theme.navy.opacity(0.7))
                        .overlay(Text("?").font(Theme.font(barW * 0.9, .black)).foregroundStyle(.white).fixedSize())
                        .frame(width: barW, height: barH)
                        .overlay(Capsule().stroke(Color.white, lineWidth: max(2, 3 * scale)))
                }
            }
            .frame(width: w, height: h, alignment: .bottom)
        }
    }
}
