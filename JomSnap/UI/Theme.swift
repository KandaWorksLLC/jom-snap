import SwiftUI

/// Jom Snap!'s own bright party look: sky gradients, chunky rounded type, white cards with a solid "lip", bouncy motion.
enum Theme {
    static let navy = Color(red: 0.12, green: 0.14, blue: 0.33)
    static let sun = Color(red: 1.0, green: 0.82, blue: 0.2)
    static let coral = Color(red: 1.0, green: 0.36, blue: 0.48)
    static let mint = Color(red: 0.18, green: 0.9, blue: 0.66)
    static let sky = LinearGradient(colors: [Color(red: 0.25, green: 0.72, blue: 1.0), Color(red: 0.48, green: 0.36, blue: 1.0)],
                                    startPoint: .top, endPoint: .bottom)
    static let party = LinearGradient(colors: [coral, Color(red: 1.0, green: 0.6, blue: 0.15)], startPoint: .leading, endPoint: .trailing)
    static let bounce = Animation.spring(response: 0.45, dampingFraction: 0.62)

    static func font(_ size: CGFloat, _ weight: Font.Weight = .heavy) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }
}

extension View {
    /// A thick dark outline around text, like a sticker.
    func outlined(_ color: Color = Theme.navy, width: CGFloat = 2) -> some View {
        self
            .shadow(color: color, radius: 0, x: width, y: width)
            .shadow(color: color, radius: 0, x: -width, y: -width)
            .shadow(color: color, radius: 0, x: -width, y: width)
            .shadow(color: color, radius: 0, x: width, y: -width)
    }

    /// White card with a colored "lip" underneath.
    func partyCard(_ lip: Color = Theme.navy.opacity(0.35), radius: CGFloat, scale: CGFloat) -> some View {
        self
            .background(
                RoundedRectangle(cornerRadius: radius)
                    .fill(Color.white)
                    .shadow(color: lip, radius: 0, x: 0, y: 7 * scale)
            )
    }
}

/// A gradient pill with a white border, for banners and titles.
struct PillBanner: View {
    let text: String
    var size: CGFloat
    var fill: LinearGradient = Theme.party

    var body: some View {
        Text(text)
            .font(Theme.font(size, .black))
            .foregroundStyle(.white)
            .outlined(Theme.navy.opacity(0.6), width: max(1, size / 22))
            .padding(.horizontal, size * 0.7)
            .padding(.vertical, size * 0.25)
            .background(
                Capsule().fill(fill)
                    .overlay(Capsule().stroke(Color.white, lineWidth: max(2, size / 12)))
                    .shadow(color: Theme.navy.opacity(0.45), radius: 0, x: 0, y: size / 8)
            )
    }
}

/// Chunky rounded progress bar.
struct ChunkyBar: View {
    let value: Double
    let width: CGFloat
    let height: CGFloat

    var body: some View {
        ZStack(alignment: .leading) {
            Capsule().fill(Color.white.opacity(0.85))
            Capsule().fill(Theme.party)
                .frame(width: max(height, width * CGFloat(min(1, max(0, value)))))
                .padding(height * 0.18)
        }
        .frame(width: width, height: height)
        .overlay(Capsule().stroke(Theme.navy.opacity(0.4), lineWidth: 2))
    }
}

/// Falling confetti for the results screen.
struct ConfettiView: View {
    private struct Bit { let x: CGFloat; let speed: CGFloat; let spin: Double; let color: Color; let size: CGFloat; let phase: CGFloat }
    private let bits: [Bit] = (0..<90).map { _ in
        Bit(x: .random(in: 0...1), speed: .random(in: 0.08...0.22), spin: .random(in: 1...4),
            color: [Theme.coral, Theme.sun, Theme.mint, Color(red: 0.3, green: 0.6, blue: 1), .white].randomElement()!,
            size: .random(in: 6...14), phase: .random(in: 0...1))
    }
    private let start = Date()

    var body: some View {
        TimelineView(.animation) { tl in
            Canvas { ctx, size in
                let t = CGFloat(tl.date.timeIntervalSince(start))
                for b in bits {
                    let y = ((b.phase + t * b.speed).truncatingRemainder(dividingBy: 1.1) - 0.05) * size.height
                    let x = b.x * size.width + sin(t * 2 + b.phase * 10) * 20
                    var c = ctx
                    c.translateBy(x: x, y: y)
                    c.rotate(by: .radians(Double(t) * b.spin))
                    c.fill(Path(CGRect(x: -b.size / 2, y: -b.size / 4, width: b.size, height: b.size / 2)), with: .color(b.color))
                }
            }
        }
        .allowsHitTesting(false)
    }
}

/// Slowly turning sunburst rays, for menus and celebrations.
struct SunburstView: View {
    var body: some View {
        TimelineView(.animation) { tl in
            Canvas { ctx, size in
                let c = CGPoint(x: size.width / 2, y: size.height / 2)
                let r = hypot(size.width, size.height)
                let spin = tl.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 120) / 120 * 2 * Double.pi
                for i in 0..<18 {
                    let a0 = spin + Double(i) * 2 * Double.pi / 18
                    let a1 = a0 + Double.pi / 18
                    var p = Path()
                    p.move(to: c)
                    p.addLine(to: CGPoint(x: c.x + r * CGFloat(cos(a0)), y: c.y + r * CGFloat(sin(a0))))
                    p.addLine(to: CGPoint(x: c.x + r * CGFloat(cos(a1)), y: c.y + r * CGFloat(sin(a1))))
                    p.closeSubpath()
                    ctx.fill(p, with: .color(.white.opacity(0.12)))
                }
            }
        }
        .allowsHitTesting(false)
    }
}
