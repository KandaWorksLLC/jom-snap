import SwiftUI

/// The night market look (Kelvin, 2026-12-30: "polished, Nintendo-like, user friendly"): one rounded typeface, white
/// panels with a soft solid lip, dark ink text, and one red for the thing to press. Color belongs to the players and
/// the 3D art; the interface around them stays quiet.
enum Theme {
    static let ink = Color(red: 0.125, green: 0.145, blue: 0.29)
    /// Second line of text on a white panel.
    static let soft = Color(red: 0.235, green: 0.267, blue: 0.408)
    static let red = Color(red: 0.949, green: 0.231, blue: 0.184)
    static let redLip = Color(red: 0.702, green: 0.133, blue: 0.106)
    static let sun = Color(red: 1.0, green: 0.76, blue: 0.10)
    static let green = Color(red: 0.122, green: 0.663, blue: 0.341)
    static let blue = Color(red: 0.082, green: 0.529, blue: 0.91)
    /// Behind the phone's own pages.
    static let page = Color(red: 0.902, green: 0.918, blue: 0.965)
    /// Wells, empty dots and tracks on a white panel.
    static let well = Color(red: 0.914, green: 0.925, blue: 0.969)
    static let track = Color(red: 0.835, green: 0.851, blue: 0.918)
    static let lip = Color(red: 0.094, green: 0.11, blue: 0.275).opacity(0.18)
    static let bounce = Animation.spring(response: 0.42, dampingFraction: 0.68)

    /// M PLUS Rounded 1c (SIL Open Font License), in the two weights the game uses. Letters it doesn't have, such as
    /// Chinese names, fall back to the iPhone's own font.
    static func font(_ size: CGFloat, _ weight: Font.Weight = .heavy) -> Font {
        .custom(weight == .black ? "RoundedMplus1c-Black" : "RoundedMplus1c-ExtraBold", fixedSize: size)
    }
}

extension View {
    /// A border around text, for the few words that sit straight on the picture.
    func outlined(_ color: Color = Theme.ink, width: CGFloat = 2) -> some View {
        self
            .shadow(color: color, radius: 0, x: width, y: width)
            .shadow(color: color, radius: 0, x: -width, y: -width)
            .shadow(color: color, radius: 0, x: -width, y: width)
            .shadow(color: color, radius: 0, x: width, y: -width)
    }

    /// The panel everything sits on: a rounded shape with a soft solid lip underneath.
    func panel(_ fill: Color = .white, lip: Color = Theme.lip, radius: CGFloat, depth: CGFloat) -> some View {
        self.background(
            ZStack {
                RoundedRectangle(cornerRadius: radius, style: .continuous).fill(lip).offset(y: depth)
                RoundedRectangle(cornerRadius: radius, style: .continuous).fill(fill)
            }
        )
    }
}

/// A title or a call on the picture: white with ink letters, or red or ink with white ones.
struct PillBanner: View {
    enum Tone { case white, red, ink, color(Color) }

    let text: String
    var size: CGFloat
    var tone: Tone = .white

    private var fill: Color {
        switch tone {
        case .white: return .white
        case .red: return Theme.red
        case .ink: return Theme.ink
        case let .color(c): return c
        }
    }
    private var isWhite: Bool { if case .white = tone { return true } else { return false } }
    private var lip: Color { if case .red = tone { return Theme.redLip } else { return Theme.lip } }

    var body: some View {
        Text(text)
            .font(Theme.font(size, .black))
            .foregroundStyle(isWhite ? Theme.ink : Color.white)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .padding(.horizontal, size * 0.7)
            .padding(.bottom, size * 0.05)
            .frame(minHeight: size * 1.5)
            .panel(fill, lip: lip, radius: size * 0.75, depth: size * 0.14)
    }
}

/// A plain rounded progress bar.
struct ChunkyBar: View {
    let value: Double
    let width: CGFloat
    let height: CGFloat
    var color: Color = Theme.red

    var body: some View {
        ZStack(alignment: .leading) {
            Capsule().fill(Color.white)
            Capsule().fill(color)
                .frame(width: max(height * 0.64, (width - height * 0.36) * CGFloat(min(1, max(0, value)))))
                .padding(height * 0.18)
        }
        .frame(width: width, height: height)
    }
}

/// The ring that fills while a hand holds still: the same everywhere something is picked.
struct HoldRing: View {
    let progress: Double
    let color: Color
    let width: CGFloat
    var track: Color = Theme.track

    var body: some View {
        ZStack {
            Circle().stroke(track, lineWidth: width)
            Circle().trim(from: 0, to: CGFloat(min(1, max(0, progress))))
                .stroke(color, style: StrokeStyle(lineWidth: width, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .padding(width / 2)
    }
}

/// A player's animal buddy in a circle of their color. Each of the four colors has its own animal, so a player can
/// find themselves by color or by animal.
struct BuddyView: View {
    let slot: Int
    let size: CGFloat
    var border = true

    var body: some View {
        Image(PlayerPalette.buddy(slot).face)
            .resizable()
            .interpolation(.high)
            .scaledToFit()
            .frame(width: size, height: size)
            .background(PlayerPalette.color(slot))
            .clipShape(Circle())
            .overlay(Circle().strokeBorder(Color.white, lineWidth: border ? max(2, size * 0.055) : 0))
    }
}

/// The camera lens that stands for the "o" in Jom.
struct LensDot: View {
    let size: CGFloat
    var on = true

    var body: some View {
        ZStack {
            Circle().fill(Color.white)
            Circle().fill(on ? Theme.ink : Color(red: 0.79, green: 0.81, blue: 0.89)).padding(size * 0.13)
            Circle().fill(on ? Color(red: 0.243, green: 0.388, blue: 0.91) : Color(red: 0.87, green: 0.88, blue: 0.94)).padding(size * 0.26)
            Circle().fill(Color.white).frame(width: size * 0.15, height: size * 0.15).offset(x: -size * 0.09, y: -size * 0.09)
        }
        .frame(width: size, height: size)
    }
}

/// Falling confetti for the results screen.
struct ConfettiView: View {
    private struct Bit { let x: CGFloat; let speed: CGFloat; let spin: Double; let color: Color; let size: CGFloat; let phase: CGFloat }
    private let bits: [Bit] = (0..<90).map { _ in
        Bit(x: .random(in: 0...1), speed: .random(in: 0.08...0.22), spin: .random(in: 1...4),
            color: [Theme.red, Theme.sun, Theme.green, PlayerPalette.colors[0], .white].randomElement()!,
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

