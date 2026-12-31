import SwiftUI

/// Draws every on-screen shape for the camera world. Used live and in snapshots. Characters and props are our own 3D
/// models rendered to PNG (tools/art/nightmarket), not shapes drawn in code (Kelvin, 2026-12-11).
struct ShapesLayer: View {
    let items: [DrawItem]
    let size: CGSize
    let scale: CGFloat
    let time: Double
    var frozen = false

    private var portrait: Bool { size.height > size.width }
    private func pt(_ p: CGPoint) -> CGPoint { CGPoint(x: p.x * size.width, y: p.y * size.height) }

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                switch item {
                case let .box(r, solid, alpha, look):
                    BuddySprite(look: look, solid: solid, time: frozen ? 0 : time)
                        .opacity(alpha)
                        .frame(width: r.width * size.width, height: r.height * size.height)
                        .position(x: r.midX * size.width, y: r.midY * size.height)
                case let .goodie(center, radius, solid, collected):
                    StarGoodie(solid: solid, collected: collected, time: frozen ? 0 : time)
                        .frame(width: radius * size.height * 2, height: radius * size.height * 2)
                        .position(pt(center))
                case let .watcher(look, facing, slot, count, card, label):
                    WatcherView(look: look, facing: facing, slot: slot, count: count, card: card, label: label,
                                scale: scale, time: frozen ? 0 : time)
                        .frame(width: size.width, height: size.height)
                case let .facePrompt(raw, live):
                    FacePromptCard(goal: FaceGoal(rawValue: raw) ?? .bigO, scale: scale * (live ? 0.7 : 1.15), time: time)
                        .position(x: live ? (portrait ? size.width / 2 : size.width * 0.86) : size.width / 2,
                                  y: live ? size.height * (portrait ? 0.2 : 0.3) : size.height * 0.45)
                        .animation(.spring(response: 0.5, dampingFraction: 0.7), value: live)
                case let .sprite(name, center, side, alpha, angle):
                    Image(name)
                        .resizable()
                        .interpolation(.high)
                        .scaledToFit()
                        .frame(width: side * size.height, height: side * size.height)
                        .rotationEffect(.degrees(angle))
                        .opacity(alpha)
                        .position(pt(center))
                case let .popText(center, text, good, h):
                    let f = max(14, h * size.height * 0.44)
                    Text(text)
                        .font(Theme.font(f, .black))
                        .foregroundStyle(good ? Theme.ink : Color.white)
                        .padding(.horizontal, f * 0.4)
                        .frame(height: f * 1.24)
                        .panel(good ? .white : Theme.red, radius: f * 0.42, depth: f * 0.1)
                        .rotationEffect(.degrees(-4))
                        .fixedSize()
                        .position(pt(center))
                default:
                    ModeShape(item: item, size: size, scale: scale, time: time, frozen: frozen)
                }
            }
        }
        .frame(width: size.width, height: size.height)
        .allowsHitTesting(false)
    }
}

/// Something to dodge (Dodge & Grab): an angry durian or another night market pest, inside the red and white "don't
/// touch" ring. While it's a warning it's see-through, in a dashed ring showing where it will be.
struct BuddySprite: View {
    let look: BoxLook
    let solid: Bool
    let time: Double

    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height, m = min(w, h)
            ZStack {
                if solid {
                    AvoidMark(time: time, badge: false)
                        .frame(width: m * 1.16, height: m * 1.16)
                } else {
                    Circle()
                        .fill(Color.white.opacity(0.2))
                        .overlay(Circle().stroke(Color.white, style: StrokeStyle(lineWidth: max(3, m * 0.05), dash: [m * 0.14, m * 0.1])))
                        .frame(width: m * 1.1, height: m * 1.1)
                }
                Image(look.sprite)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(width: w * 0.92, height: h * 0.92)
                    .opacity(solid ? 1 : 0.6)
                    .rotationEffect(.degrees(solid ? 5 * sin(time * 3 + Double(look.variant)) : 0))
                    .offset(y: solid ? CGFloat(sin(time * 5 + Double(look.variant) * 1.3)) * m * 0.03 : 0)
                NoTouchBadge(size: max(18, m * 0.3))
                    .opacity(solid ? 1 : 0.8)
                    .frame(width: w, height: h, alignment: .topTrailing)
            }
            .frame(width: w, height: h)
        }
    }
}

/// "Don't touch!": a turning red and white ring, like a no-entry barrier, and (with `badge`) a crossed-out hand.
/// Everything to stay away from carries it, in every game, so nobody has to guess (Kelvin, 2026-12-11: kids thought
/// they had to catch the animals).
struct AvoidMark: View {
    let time: Double
    var badge = true

    static let red = Theme.red

    var body: some View {
        GeometryReader { g in
            let s = min(g.size.width, g.size.height)
            let w = max(4, s * 0.075)
            let dash = CGFloat.pi * (s - w) / 16
            ZStack {
                Circle().fill(Self.red.opacity(0.16)).padding(w * 0.5)
                Circle().strokeBorder(Color.white, lineWidth: w)
                Circle()
                    .stroke(Self.red, style: StrokeStyle(lineWidth: w, dash: [dash]))
                    .padding(w / 2)
                    .rotationEffect(.degrees(time * 40))
                if badge {
                    NoTouchBadge(size: max(18, s * 0.28))
                        .frame(width: s, height: s, alignment: .topTrailing)
                }
            }
            .frame(width: s, height: s)
            .frame(width: g.size.width, height: g.size.height)
        }
        .allowsHitTesting(false)
    }
}

/// A red badge with a crossed-out hand: "don't touch".
struct NoTouchBadge: View {
    let size: CGFloat

    var body: some View {
        Image(systemName: "hand.raised.slash.fill")
            .font(.system(size: size * 0.5, weight: .black))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(Circle().fill(Theme.red))
            .overlay(Circle().stroke(Color.white, lineWidth: max(2, size * 0.09)))
    }
}

/// A golden star to grab. See-through while it's a warning; shows its points when grabbed.
struct StarGoodie: View {
    let solid: Bool
    let collected: Bool
    let time: Double

    var body: some View {
        GeometryReader { g in
            let s = min(g.size.width, g.size.height)
            ZStack {
                Circle().fill(Color.white.opacity(solid ? 0.35 : 0.15)).scaleEffect(1.3)
                Circle().stroke(Color.white, style: StrokeStyle(lineWidth: max(3, s * 0.07), dash: solid ? [] : [s * 0.16, s * 0.12])).scaleEffect(1.3)
                Image("Star")
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(width: s * 1.15, height: s * 1.15)
                    .rotationEffect(.degrees(sin(time * 3) * 10))
                    .opacity(solid ? 1 : 0.55)
                if collected {
                    Text("+2").font(Theme.font(s * 0.62, .black)).foregroundStyle(Theme.ink)
                        .padding(.horizontal, s * 0.24)
                        .panel(radius: s * 0.3, depth: s * 0.07)
                        .fixedSize()
                        .offset(y: -s * 1.05)
                }
            }
            .frame(width: s, height: s)
            .scaleEffect(solid && !collected ? 1 + 0.06 * CGFloat(sin(time * 6)) : 1)
        }
    }
}

/// One of Statue Tag's watchers, in a row along the top of the screen: its back while players dance, its face
/// when it turns round to catch them. One model rendered from the back and the front (two pictures), flipped
/// like a card as it turns, slowly, so players see the turn coming (Kelvin, 2026-12-11: no timer). Its ring and
/// word say what to do: green "Dance!", yellow "Uh-oh!" while it turns round, red "FREEZE!" while it looks.
/// From stage 7 the first watcher's item also carries the pose to freeze in at the end.
struct WatcherView: View {
    let look: Int
    let facing: Double
    let slot: Int
    let count: Int
    let card: [Joint: CGPoint]
    let label: String
    let scale: CGFloat
    let time: Double
    @Environment(\.visibleWorld) private var visible

    private var watcher: StatueWatcher { StatueWatcher(rawValue: look) ?? .tiger }

    private enum Mood { case dance, uhOh, freeze }

    private var mood: Mood {
        let f = abs(facing)
        if f >= 0.97 { return .freeze }
        return facing >= 0.03 ? .uhOh : .dance
    }

    var body: some View {
        GeometryReader { g in
            let vis = CGRect(x: visible.minX * g.size.width, y: visible.minY * g.size.height,
                             width: visible.width * g.size.width, height: visible.height * g.size.height)
            let one = count <= 1
            let side = min(vis.height * (one ? 0.27 : 0.21), vis.width * (one ? 0.3 : 0.2))
            let xs: [CGFloat] = one ? [0.5] : (count == 2 ? [0.36, 0.64] : [0.27, 0.5, 0.73])
            let x = vis.minX + vis.width * xs[max(0, min(slot, xs.count - 1))]
            figure(side: side)
                .position(x: x, y: vis.minY + vis.height * (one ? 0.11 : 0.15) + side / 2)
            if !card.isEmpty {
                let wide = vis.width > vis.height
                MirrorCard(points: card, color: -1, label: label, scale: scale * 0.75)
                    .position(x: vis.minX + vis.width * (wide ? 0.87 : 0.5), y: vis.minY + vis.height * (wide ? 0.58 : 0.62))
            }
        }
    }

    private var color: Color {
        switch mood {
        case .dance: return Theme.green
        case .uhOh: return Theme.sun
        case .freeze: return Theme.red
        }
    }

    private var word: String {
        switch mood {
        case .dance: return "Dance!"
        case .uhOh: return "Uh-oh!"
        case .freeze: return "FREEZE!"
        }
    }

    private func figure(side: CGFloat) -> some View {
        let f = abs(facing)
        // The word goes on top: under the watcher, the middle player's name tag covered it.
        return VStack(spacing: 4 * scale) {
            Text(word)
                .font(Theme.font((count <= 1 ? 36 : 27) * scale, .black))
                .foregroundStyle(mood == .uhOh ? Theme.ink : .white)
                .padding(.horizontal, 20 * scale)
                .frame(height: (count <= 1 ? 50 : 38) * scale)
                .panel(color, radius: 25 * scale, depth: 6 * scale)
                .fixedSize()
            Image(f >= 0.5 ? watcher.front : watcher.back)
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                // Turning round: squeezed flat halfway, like a card flipping over.
                .scaleEffect(x: max(0.08, CGFloat(abs(cos(f * .pi)))), y: 1)
                .rotationEffect(.degrees(mood == .dance ? 4 * sin(time * 6 + Double(slot)) : 0))
                .frame(width: side * 1.1, height: side * 1.1)
        }
    }
}

/// A cartoon face showing the expression to copy, with its name underneath.
struct FacePromptCard: View {
    let goal: FaceGoal
    let scale: CGFloat
    let time: Double

    var body: some View {
        let d = 220 * scale
        VStack(spacing: 8 * scale) {
            PromptFace(goal: goal, time: time)
                .frame(width: d, height: d)
            Text(goal.title)
                .font(Theme.font(34 * scale, .black))
                .foregroundStyle(Theme.ink)
                .lineLimit(1)
                .fixedSize()
        }
        .padding(.horizontal, 24 * scale)
        .padding(.top, 22 * scale)
        .padding(.bottom, 14 * scale)
        .panel(radius: 44 * scale, depth: 9 * scale)
        .rotationEffect(.degrees(sin(time * 3) * 2))
    }
}

/// The face to copy, built from the goal's parts, so double faces (wink + big O, tilt + sleepy...) show both.
struct PromptFace: View {
    let goal: FaceGoal
    let time: Double

    var body: some View {
        GeometryReader { g in
            let m = min(g.size.width, g.size.height)
            let ink = Theme.ink
            let closed = goal.sleeps
            let look: CGFloat = goal.peeks ? CGFloat(sin(time * 2.5) >= 0 ? 1 : -1) * m * 0.05 : 0
            ZStack {
                Circle().fill(Color(red: 1.0, green: 0.84, blue: 0.25))
                Circle().stroke(ink, lineWidth: m * 0.035)
                // Cheeks
                HStack(spacing: m * 0.42) {
                    Ellipse().fill(Color.pink.opacity(0.45)).frame(width: m * 0.14, height: m * 0.1)
                    Ellipse().fill(Color.pink.opacity(0.45)).frame(width: m * 0.14, height: m * 0.1)
                }
                .offset(y: m * 0.1)
                // Eyes
                HStack(spacing: m * 0.2) {
                    eye(m: m, closed: closed || goal.winks, look: look, ink: ink)
                    eye(m: m, closed: closed, look: look, ink: ink)
                }
                .offset(y: -m * 0.1)
                mouth(m: m, ink: ink)
                    .offset(y: m * 0.22)
                if closed {
                    Text("z z")
                        .font(Theme.font(m * 0.16, .black))
                        .foregroundStyle(.white)
                        .outlined(ink, width: 2)
                        .offset(x: m * 0.42, y: -m * 0.42 - CGFloat(sin(time * 2)) * m * 0.03)
                }
                if goal.peeks {
                    Image(systemName: "arrow.left.and.right")
                        .font(.system(size: m * 0.16, weight: .black))
                        .foregroundStyle(Theme.ink)
                        .offset(y: -m * 0.56)
                }
            }
            .frame(width: m, height: m)
            .rotationEffect(.degrees(goal.tilts ? 22 * sin(time * 2.2).polarity : 0))
            .animation(.spring(response: 0.35, dampingFraction: 0.6), value: goal.tilts ? sin(time * 2.2).polarity : 0)
        }
    }

    @ViewBuilder
    private func eye(m: CGFloat, closed: Bool, look: CGFloat, ink: Color) -> some View {
        if closed {
            ClosedEye()
                .stroke(ink, style: StrokeStyle(lineWidth: m * 0.04, lineCap: .round))
                .frame(width: m * 0.16, height: m * 0.07)
        } else {
            ZStack {
                Ellipse().fill(Color.white).frame(width: m * 0.17, height: m * 0.21)
                Ellipse().stroke(ink, lineWidth: m * 0.025).frame(width: m * 0.17, height: m * 0.21)
                Circle().fill(ink).frame(width: m * 0.09, height: m * 0.09).offset(x: look)
            }
        }
    }

    @ViewBuilder
    private func mouth(m: CGFloat, ink: Color) -> some View {
        if goal.oMouth {
            Ellipse().fill(Color(red: 0.55, green: 0.1, blue: 0.2))
                .overlay(Ellipse().stroke(ink, lineWidth: m * 0.03))
                .frame(width: m * 0.2, height: m * 0.26)
        } else if goal.sleeps {
            Capsule().fill(ink).frame(width: m * 0.12, height: m * 0.03)
        } else {
            Smile()
                .stroke(ink, style: StrokeStyle(lineWidth: m * 0.04, lineCap: .round))
                .frame(width: m * 0.32, height: m * 0.12)
        }
    }
}

private extension Double {
    var polarity: Double { self >= 0 ? 1 : -1 }
}

struct Smile: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.minY))
        p.addQuadCurve(to: CGPoint(x: r.maxX, y: r.minY), control: CGPoint(x: r.midX, y: r.maxY * 1.6))
        return p
    }
}

/// A downward arc for a shut eye.
struct ClosedEye: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.minY))
        p.addQuadCurve(to: CGPoint(x: r.maxX, y: r.minY), control: CGPoint(x: r.midX, y: r.maxY * 2))
        return p
    }
}

/// A five-pointed star, for the "POW!" burst.
struct StarShape: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        let c = CGPoint(x: r.midX, y: r.midY), outer = min(r.width, r.height) / 2, inner = outer * 0.45
        for i in 0..<10 {
            let a = CGFloat(i) * .pi / 5 - .pi / 2
            let rad = i % 2 == 0 ? outer : inner
            let q = CGPoint(x: c.x + cos(a) * rad, y: c.y + sin(a) * rad)
            if i == 0 { p.move(to: q) } else { p.addLine(to: q) }
        }
        p.closeSubpath()
        return p
    }
}
