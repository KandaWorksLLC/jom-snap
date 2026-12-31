import SwiftUI

// The game's own screens: title, "Who's playing?", the game and stage picker, and "Joooom... SNAP!".

private struct PortraitLayoutKey: EnvironmentKey {
    static let defaultValue = false
}

private struct VisibleWorldKey: EnvironmentKey {
    static let defaultValue = CGRect(x: 0, y: 0, width: 1, height: 1)
}

private struct InWorldKey: EnvironmentKey {
    static let defaultValue = false
}

private struct TopCutoutKey: EnvironmentKey {
    static let defaultValue: CGFloat = 0
}

private struct SideCutoutKey: EnvironmentKey {
    static let defaultValue: CGFloat = 0
}

extension EnvironmentValues {
    /// The game screen is upright (tabletop mode held in portrait).
    var portraitLayout: Bool {
        get { self[PortraitLayoutKey.self] }
        set { self[PortraitLayoutKey.self] = newValue }
    }

    /// The players stand in the game world, which brings its own ground (Tug of War's mud).
    var inGameWorld: Bool {
        get { self[InWorldKey.self] }
        set { self[InWorldKey.self] = newValue }
    }

    /// How far the phone's Dynamic Island or notch reaches down from the top edge, in points (0 on the TV).
    var topCutout: CGFloat {
        get { self[TopCutoutKey.self] }
        set { self[TopCutoutKey.self] = newValue }
    }

    /// How far the Dynamic Island or notch reaches in from the side when the phone lies down, in points (0 on the TV).
    /// iOS gives the same on both sides, so nothing moves when the phone is turned round.
    var sideCutout: CGFloat {
        get { self[SideCutoutKey.self] }
        set { self[SideCutoutKey.self] = newValue }
    }

    /// The part of the camera world that is on screen (normalized). The world fills the screen, so a screen of
    /// another shape than the camera crops its edges (e.g. the iPhone Duo's inner screen).
    var visibleWorld: CGRect {
        get { self[VisibleWorldKey.self] }
        set { self[VisibleWorldKey.self] = newValue }
    }
}

// MARK: - Joooom... SNAP!

/// "Joooom... SNAP!" along the bottom of the screen (Kelvin, 2026-12-11), in place of a 3-2-1 countdown that hid the
/// game. Its "o"s are camera lenses that open one after another, with a rising note each (GameEngine.jomStretch), so
/// the row shows how close the snap is. At the snapshot the bar turns into "SNAP!" while the shutter closes and
/// opens on the photo (ShutterFlash). Boss Battle says "Ohhhhh SNAP!" instead, in storm colors, and its snap is a
/// lightning strike.
struct JomSnapLayer: View {
    @ObservedObject var engine: GameEngine
    let scale: CGFloat
    let size: CGSize
    @Environment(\.portraitLayout) private var portrait

    static let electric = Color(red: 0.35, green: 0.85, blue: 1)
    /// How many lenses, or "h"s, the word has. Each one takes two of the engine's notes.
    private static let count = 6

    private var sinceSnap: Double { engine.clock - engine.snapAt }
    /// The SNAP! part stays up a moment into the reveal.
    private var snapping: Bool { sinceSnap >= 0 && sinceSnap < 1.6 && (engine.phase == .snapshot || engine.phase == .reveal) }
    private var thunder: Bool { engine.mode.kind.thunderSnap }
    /// Letter size. The whole bar fits across the screen with room to spare.
    private var letter: CGFloat { min(68 * scale, size.width / 9.5) }

    var body: some View {
        ZStack {
            if let stretch = engine.jomStretch {
                word(stretch)
            } else if snapping {
                snapWord(sinceSnap)
            }
        }
        .padding(.bottom, 26 * scale)
        .frame(width: size.width, height: size.height, alignment: .bottom)
        .allowsHitTesting(false)
    }

    private func word(_ stretch: Double) -> some View {
        let at = stretch * Double(Self.count)
        let f = letter
        return HStack(spacing: f * 0.04) {
            Text(thunder ? "O" : "J")
            ForEach(0..<Self.count, id: \.self) { i in
                // The newest one swells for a moment as it opens.
                let on = at > Double(i) + 0.05
                let swell = on ? max(0, 1 - (at - Double(i)) * 2.2) : 0
                Group {
                    if thunder {
                        Text("h").foregroundStyle(on ? Theme.sun : Color.white.opacity(0.35))
                    } else {
                        LensDot(size: f * 0.88, on: on)
                    }
                }
                .scaleEffect(1 + 0.16 * CGFloat(swell))
            }
            if !thunder { Text("m") }
        }
        .font(Theme.font(f, .black))
        .foregroundStyle(.white)
        .fixedSize()
        .padding(.horizontal, f * 0.46)
        .frame(height: f * 1.2)
        .panel(thunder ? Theme.ink : Theme.red, lip: thunder ? Color.black.opacity(0.35) : Theme.redLip, radius: f * 0.6, depth: f * 0.12)
    }

    /// SNAP! lands at full size with a little shake, then fades.
    private func snapWord(_ t: Double) -> some View {
        let f = letter * 1.3
        let grow = CGFloat(min(1, 0.5 + t * 5))
        let shake = CGFloat(sin(t * 70)) * f * 0.05 * CGFloat(max(0, 1 - t * 3))
        return HStack(spacing: f * 0.16) {
            if thunder {
                Image(systemName: "bolt.fill").font(.system(size: f * 0.7, weight: .black)).foregroundStyle(Theme.sun)
            } else {
                LensDot(size: f * 0.8)
            }
            Text("SNAP!").font(Theme.font(f, .black)).foregroundStyle(thunder ? Color.white : Theme.red)
        }
        .fixedSize()
        .padding(.horizontal, f * 0.4)
        .frame(height: f * 1.25)
        .panel(thunder ? Theme.ink : .white, lip: thunder ? Color.black.opacity(0.35) : Theme.lip, radius: f * 0.62, depth: f * 0.12)
        .scaleEffect(grow)
        .offset(x: shake)
        .opacity(t > 1.2 ? max(0, 1 - (t - 1.2) / 0.4) : 1)
    }
}

/// The SNAP! moment, like a camera taking the picture: iris blades close in from the edges, open again on the
/// frozen photo, and a white flash fades out. Only on screen; the picture itself was already taken.
struct ShutterFlash: View {
    /// Seconds since the snap.
    let t: Double

    static let length = 0.62

    var body: some View {
        Canvas { ctx, size in
            // Closed by 0.09 s, held shut to 0.14 s, open again by 0.34 s.
            let close: Double = t < 0.09 ? t / 0.09 : (t < 0.14 ? 1 : max(0, 1 - (t - 0.14) / 0.2))
            if close > 0.001 {
                let c = CGPoint(x: size.width / 2, y: size.height / 2)
                let big = hypot(size.width, size.height) / 2 * 1.05
                let eased = 1 - pow(1 - close, 2)
                let r = big * CGFloat(1 - eased)
                let n = 7
                let turn = CGFloat(eased) * 0.9
                let v: [CGPoint] = (0..<n).map { i in
                    let a = turn + CGFloat(i) * 2 * .pi / CGFloat(n)
                    return CGPoint(x: c.x + cos(a) * r, y: c.y + sin(a) * r)
                }
                // Blade i fills the space between the extensions of the aperture's edges at its two corners.
                for i in 0..<n {
                    let p0 = v[i], p1 = v[(i + 1) % n], prev = v[(i + n - 1) % n]
                    func unit(_ a: CGPoint, _ b: CGPoint) -> CGPoint {
                        let d = hypot(b.x - a.x, b.y - a.y)
                        return d > 0.001 ? CGPoint(x: (b.x - a.x) / d, y: (b.y - a.y) / d)
                                         : CGPoint(x: cos(turn + CGFloat(i) * 2 * .pi / CGFloat(n) + .pi / 2), y: sin(turn + CGFloat(i) * 2 * .pi / CGFloat(n) + .pi / 2))
                    }
                    let e0 = unit(prev, p0), e1 = unit(p0, p1)
                    let far = big * 3
                    var blade = Path()
                    blade.move(to: p0)
                    blade.addLine(to: p1)
                    blade.addLine(to: CGPoint(x: p1.x + e1.x * far, y: p1.y + e1.y * far))
                    blade.addLine(to: CGPoint(x: p0.x + e0.x * far, y: p0.y + e0.y * far))
                    blade.closeSubpath()
                    let shade = i % 2 == 0 ? Color(red: 0.16, green: 0.17, blue: 0.23) : Color(red: 0.22, green: 0.23, blue: 0.3)
                    ctx.fill(blade, with: .color(shade))
                    var edge = Path()
                    edge.move(to: p0)
                    edge.addLine(to: CGPoint(x: p0.x + e0.x * far, y: p0.y + e0.y * far))
                    ctx.stroke(edge, with: .color(.white.opacity(0.18)), lineWidth: 2)
                }
            }
            // The flash, as the shutter opens.
            if t > 0.12 {
                let flash = max(0, 0.85 * (1 - (t - 0.12) / 0.45))
                if flash > 0 { ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.white.opacity(flash))) }
            }
        }
        .allowsHitTesting(false)
    }
}

/// Boss Battle's SNAP! on the whole screen: the room goes dark for a blink, then lightning lights it up twice,
/// in a soft blue-white (bright, but no long strobe).
struct StormFlash: View {
    /// Seconds since the snap.
    let t: Double

    static let length = 0.8

    private var dim: Double { t < 0.05 ? t / 0.05 * 0.45 : max(0, 0.45 * (1 - (t - 0.05) / 0.3)) }
    private var light: Double {
        switch t {
        case ..<0.05: return 0
        case ..<0.11: return 0.6
        case ..<0.16: return 0.15
        case ..<0.22: return 0.45
        default: return max(0, 0.45 * (1 - (t - 0.22) / 0.5))
        }
    }

    var body: some View {
        ZStack {
            Color(red: 0.08, green: 0.05, blue: 0.25).opacity(dim)
            Color(red: 0.85, green: 0.93, blue: 1).opacity(light)
        }
        .allowsHitTesting(false)
    }
}

/// Boss Battle's SNAP!: lightning from the boss strikes every slam zone (Kelvin, 2026-12-11: "Snap also means
/// thunder struck"). Drawn in the camera world over the frozen photo, from the snapshot's own shapes.
struct LightningLayer: View {
    let items: [DrawItem]
    /// Seconds since the snap.
    let t: Double

    static let length = 0.9

    /// Small repeatable random numbers, so a bolt keeps its shape from frame to frame.
    private struct Seeded {
        var state: UInt64
        mutating func next() -> CGFloat {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            return CGFloat((state >> 33) % 10000) / 10000
        }
    }

    /// A jagged line from a to b, zigzagging most in the middle.
    private static func bolt(_ a: CGPoint, _ b: CGPoint, seed: UInt64, jag: CGFloat) -> [CGPoint] {
        var rng = Seeded(state: seed &+ 99)
        let n = 11
        let dx = b.x - a.x, dy = b.y - a.y
        let len = max(1, hypot(dx, dy))
        let nx = -dy / len, ny = dx / len
        var pts = [a]
        for k in 1..<n {
            let f = CGFloat(k) / CGFloat(n)
            let off = (rng.next() - 0.5) * 2 * jag * (1 - abs(f - 0.5))
            pts.append(CGPoint(x: a.x + dx * f + nx * off, y: a.y + dy * f + ny * off))
        }
        pts.append(b)
        return pts
    }

    /// How bright the bolts are: a strike, a blink, a second strike, then they fade.
    private var glow: Double {
        switch t {
        case ..<0.12: return 1
        case ..<0.16: return 0.3
        case ..<0.3: return 1
        default: return max(0, 1 - (t - 0.3) / 0.6)
        }
    }

    var body: some View {
        Canvas { ctx, sz in
            var from = CGPoint(x: sz.width / 2, y: 0)
            var zones: [CGRect] = []
            for item in items {
                switch item {
                case let .boss(center, side, _, _, _, _, _):
                    from = CGPoint(x: center.x * sz.width, y: (center.y + side * 0.3) * sz.height)
                case let .slam(r, warn, _, crate) where !warn && crate == nil:
                    zones.append(CGRect(x: r.minX * sz.width, y: r.minY * sz.height, width: r.width * sz.width, height: r.height * sz.height))
                default:
                    break
                }
            }
            let o = glow
            guard o > 0.01 else { return }
            // The bolt grows down in the first moment of the strike; the second strike takes a new path.
            let grow = min(1, t / 0.07)
            let strike: UInt64 = t < 0.16 ? 0 : 1
            let electric = JomSnapLayer.electric
            for (k, z) in zones.enumerated() {
                let to = CGPoint(x: z.midX, y: z.maxY - z.height * 0.04)
                let pts = Self.bolt(from, to, seed: UInt64(k) * 7 + strike, jag: max(z.width * 0.35, sz.height * 0.04))
                let shown = max(2, Int((CGFloat(pts.count - 1) * CGFloat(grow)).rounded(.up)) + 1)
                var path = Path()
                path.addLines(Array(pts.prefix(shown)))
                // Two little forks off the main bolt.
                for (j, at) in [3, 6].enumerated() where at < shown - 1 {
                    let a = pts[at]
                    var rng = Seeded(state: UInt64(k * 31 + j) &+ strike)
                    let side: CGFloat = j == 0 ? -1 : 1
                    let b = CGPoint(x: a.x + side * z.width * (0.3 + 0.3 * rng.next()), y: a.y + sz.height * (0.06 + 0.05 * rng.next()))
                    path.addLines(Self.bolt(a, b, seed: UInt64(k * 13 + j) &+ strike, jag: z.width * 0.08))
                }
                let joins = StrokeStyle(lineWidth: 1, lineCap: .round, lineJoin: .round)
                var wide = joins, mid = joins, core = joins
                wide.lineWidth = sz.height * 0.035
                mid.lineWidth = sz.height * 0.014
                core.lineWidth = max(2, sz.height * 0.006)
                ctx.stroke(path, with: .color(electric.opacity(0.35 * o)), style: wide)
                ctx.stroke(path, with: .color(Color(red: 0.75, green: 0.95, blue: 1).opacity(0.85 * o)), style: mid)
                ctx.stroke(path, with: .color(.white.opacity(o)), style: core)
                guard grow >= 1 else { continue }
                // Where it strikes: a glow on the ground and sparks flying out.
                let w = z.width * 1.3, h = max(z.width * 0.4, sz.height * 0.05)
                let spot = CGRect(x: to.x - w / 2, y: to.y - h / 2, width: w, height: h)
                ctx.fill(Path(ellipseIn: spot), with: .radialGradient(Gradient(colors: [.white.opacity(0.9 * o), electric.opacity(0.6 * o), .clear]),
                                                                       center: to, startRadius: 0, endRadius: w / 2))
                let spread = CGFloat(min(1, (t - 0.07) / 0.3))
                for s in 0..<7 {
                    let a = -CGFloat.pi * (0.1 + 0.8 * CGFloat(s) / 6)
                    let r0 = z.width * (0.15 + 0.4 * spread), r1 = r0 + z.width * 0.18
                    var spark = Path()
                    spark.move(to: CGPoint(x: to.x + cos(a) * r0, y: to.y + sin(a) * r0 * 0.8))
                    spark.addLine(to: CGPoint(x: to.x + cos(a) * r1, y: to.y + sin(a) * r1 * 0.8))
                    ctx.stroke(spark, with: .color(Theme.sun.opacity(o * Double(1 - spread * 0.7))),
                               style: StrokeStyle(lineWidth: max(2, sz.height * 0.006), lineCap: .round))
                }
            }
        }
        .allowsHitTesting(false)
    }
}

// MARK: - Game and stage picker

/// The game picker: the chosen game's own scene fills the screen, its name and what to do sit at the top, and one row
/// of tiles runs along the bottom. The main player's hand steers (see `GameEngine.updateMenu`); a small live picture
/// at the top right shows everyone that they are in view. Stages use the same screen.
struct StagingOverlay: View {
    @ObservedObject var engine: GameEngine
    let scale: CGFloat
    let size: CGSize
    @Environment(\.portraitLayout) private var portrait
    @Environment(\.topCutout) private var cutout
    @Environment(\.sideCutout) private var side
    /// What the scene shows once the hand has moved off the tiles: the last one it was on.
    @State private var lastPick: Pick?

    private enum Pick: Hashable { case tile(MenuTile), stage(GameStage) }

    private var picks: [Pick] {
        engine.showingStages
            ? engine.menuRange.compactMap { $0 < GameStage.count ? .stage(GameStage(kind: engine.stagesFor, index: $0)) : nil }
            : MenuPages.tiles(engine.menuPage, portrait: portrait).map { .tile($0) }
    }
    private var hovered: Pick? {
        guard let i = engine.menuHover, i < picks.count else { return nil }
        return picks[i]
    }
    private var shown: Pick? {
        if let hovered { return hovered }
        if let lastPick, picks.contains(lastPick) { return lastPick }
        return picks.first
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            Backdrop(name: hero, size: size)
                .id(hero)
                .transition(.opacity)
            info
                .padding(.leading, max(30 * scale, side + 8))
                .padding(.top, portrait ? max(86 * scale, cutout + 8) : 28 * scale)
            team
                .padding(.trailing, max(30 * scale, side))
                // Upright, the phone's gear button is in the corner.
                .padding(.top, portrait ? max(330 * scale, cutout + 240 * scale) : 28 * scale)
                .frame(width: size.width, alignment: .trailing)
            ForEach(Array(picks.enumerated()), id: \.element) { i, pick in tile(i, pick) }
            arrow(-1)
            if engine.menuHasPages { arrow(1) }
            if engine.menuCursor == nil {
                HintPill(text: engine.hint, scale: scale)
                    .frame(width: size.width)
                    .position(x: size.width / 2, y: size.height * (portrait ? 0.47 : 0.575))
            }
            pointer
        }
        .frame(width: size.width, height: size.height)
        .animation(Theme.bounce, value: engine.menuHover)
        .animation(Theme.bounce, value: engine.menuArrow)
        .animation(Theme.bounce, value: engine.showingStages)
        .animation(Theme.bounce, value: engine.menuPage)
        .onChange(of: hovered) { _, now in if let now { lastPick = now } }
    }

    private var hero: String {
        switch shown {
        case let .tile(.mode(k)): return k.hero
        case let .stage(st): return st.kind.hero
        default: return "HeroParty"
        }
    }

    // MARK: What it is

    @ViewBuilder private var info: some View {
        switch shown {
        case let .stage(st):
            card(title: st.title, text: st.twist) {
                PickChip(text: "Stage \(st.number)", dark: true, scale: scale)
                HStack(spacing: 3 * scale) {
                    ForEach(0..<3, id: \.self) { k in
                        Image(systemName: "star.fill").foregroundStyle(k < engine.stars(st) ? Theme.sun : Theme.track)
                    }
                }
                .font(.system(size: 24 * scale, weight: .black))
            }
        case let .tile(.mode(k)):
            card(title: k.title, text: k.howTo) {
                PickChip(text: k.minPlayers > 1 ? "\(k.minPlayers) to 4" : "1 to 4", symbol: "person.2.fill", scale: scale)
                if k.isNew { PickChip(text: "New", dark: true, scale: scale) }
            }
        default:
            card(title: "Party Mix", text: "Three surprise games, one big winner!") {
                PickChip(text: "1 to 4", symbol: "person.2.fill", scale: scale)
            }
        }
    }

    private func card<Chips: View>(title: String, text: String, @ViewBuilder chips: () -> Chips) -> some View {
        VStack(alignment: .leading, spacing: 4 * scale) {
            Text(title)
                .font(Theme.font(50 * scale, .black)).foregroundStyle(Theme.ink)
                .lineLimit(1).minimumScaleFactor(0.6)
            Text(text)
                .font(Theme.font(22 * scale, .heavy)).foregroundStyle(Theme.soft)
                .lineLimit(2).minimumScaleFactor(0.8)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 10 * scale) { chips() }
                .padding(.top, 8 * scale)
        }
        .padding(.horizontal, 28 * scale)
        .padding(.top, 12 * scale)
        .padding(.bottom, 20 * scale)
        .frame(width: min(470 * scale, size.width - 60 * scale), alignment: .leading)
        .panel(radius: 36 * scale, depth: 8 * scale)
    }

    // MARK: Who's here

    private var team: some View {
        VStack(alignment: .trailing, spacing: 14 * scale) {
            HStack(spacing: 7 * scale) {
                ForEach(engine.players) { p in
                    BuddyView(slot: p.slot, size: 48 * scale, border: false)
                        .opacity(engine.clock - p.lastSeen > 2 ? 0.35 : 1)
                }
            }
            .padding(6 * scale)
            .panel(radius: 30 * scale, depth: 7 * scale)
            // The phone's own gear button sits in this corner when the game is on the phone.
            .padding(.trailing, engine.tvConnected || portrait ? 0 : 84)
            MirrorView(engine: engine, height: 132 * scale)
        }
    }

    // MARK: Tiles

    private func tile(_ i: Int, _ pick: Pick) -> some View {
        let r = MenuLayout.rect(i, count: picks.count, portrait: portrait)
        let on = engine.menuHover == i
        let w = r.width * size.width, h = r.height * size.height
        return Group {
            switch pick {
            case let .tile(.mode(k)): PickTile(title: k.title, art: k.art, scale: scale, ring: on ? engine.pointerColor : nil)
            case .tile(.party): PickTile(title: "Party Mix", art: "TileParty", scale: scale, ring: on ? engine.pointerColor : nil)
            case let .stage(st): StageTile(stage: st, earned: engine.stars(st), scale: scale, ring: on ? engine.pointerColor : nil)
            }
        }
        // The chosen tile is drawn at full size and the others smaller, never zoomed past it, so it stays sharp.
        .frame(width: w * (on ? 1.16 : 0.9), height: h * (on ? (portrait ? 1.06 : 0.86) : (portrait ? 0.88 : 0.64)))
        .position(x: r.midX * size.width, y: r.maxY * size.height - h * (on ? (portrait ? 0.5 : 0.52) : (portrait ? 0.5 : 0.44)))
        .zIndex(on ? 1 : 0)
        .onTapGesture {
            switch pick {
            case let .tile(t): engine.choose(t)
            case let .stage(st): engine.pick(stage: st)
            }
        }
    }

    private func arrow(_ d: Int) -> some View {
        let r = MenuLayout.arrowRect(d, portrait: portrait)
        let side = 76 * scale
        let on = engine.menuArrow == d
        // On the first page the left arrow goes back: from the stages to the games, from the games to "Who's playing?".
        let back = d < 0 && engine.menuPage == 0
        let players = back && !engine.showingStages
        return ZStack {
            Circle().fill(Theme.lip).offset(y: 7 * scale)
            Circle().fill(Color.white)
            Image(systemName: players ? "person.2.fill" : (back ? "arrow.uturn.backward" : (d < 0 ? "chevron.left" : "chevron.right")))
                .font(.system(size: side * (players ? 0.38 : 0.44), weight: .black))
                .foregroundStyle(Theme.ink)
            if on { HoldRing(progress: engine.menuHoverProgress, color: engine.pointerColor, width: 8 * scale) }
        }
        .frame(width: side, height: side)
        .position(x: r.midX * size.width, y: r.midY * size.height)
        .onTapGesture { engine.turnPage(d) }
        .accessibilityLabel(players ? "Change players" : (back ? "Back" : (d < 0 ? "Page back" : "More")))
    }

    @ViewBuilder private var pointer: some View {
        if let c = engine.menuCursor {
            HandPointer(slot: engine.pointerSlot,
                        progress: engine.menuHover != nil || engine.menuArrow != nil ? engine.menuHoverProgress : 0,
                        scale: scale)
                .position(x: c.x * size.width, y: c.y * size.height)
                .zIndex(2)
        }
    }
}

/// A small rounded fact on the picker's card: how many can play, New, the stage number.
struct PickChip: View {
    let text: String
    var symbol: String?
    var dark = false
    let scale: CGFloat

    var body: some View {
        HStack(spacing: 7 * scale) {
            if let symbol { Image(systemName: symbol).font(.system(size: 17 * scale, weight: .black)) }
            Text(text).font(Theme.font(20 * scale, .black))
        }
        .foregroundStyle(dark ? Color.white : Theme.ink)
        .padding(.horizontal, 16 * scale)
        .frame(height: 38 * scale)
        .background(Capsule().fill(dark ? Theme.ink : Theme.well))
        .fixedSize()
    }
}

/// A game on the picker: its picture on a white card, with the pointing player's color around the chosen one.
struct PickTile<Badge: View>: View {
    let title: String
    let art: String
    let scale: CGFloat
    let ring: Color?
    @ViewBuilder let badge: () -> Badge

    init(title: String, art: String, scale: CGFloat, ring: Color?, @ViewBuilder badge: @escaping () -> Badge) {
        self.title = title
        self.art = art
        self.scale = scale
        self.ring = ring
        self.badge = badge
    }

    var body: some View {
        let on = ring != nil
        let r = (on ? 32 : 25) * scale
        VStack(spacing: 0) {
            GeometryReader { g in
                Image(art)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFill()
                    .frame(width: g.size.width, height: g.size.height)
                    .clipShape(RoundedRectangle(cornerRadius: r * 0.76, style: .continuous))
            }
            HStack(spacing: 8 * scale) {
                Text(title)
                    .font(Theme.font((on ? 28 : 19) * scale, .black)).foregroundStyle(Theme.ink)
                    .lineLimit(1).minimumScaleFactor(0.6)
                badge()
            }
            .padding(.horizontal, 4 * scale)
            .frame(height: (on ? 44 : 32) * scale)
        }
        .padding(.horizontal, (on ? 8 : 6) * scale)
        .padding(.top, (on ? 8 : 6) * scale)
        .panel(radius: r, depth: 8 * scale)
        .overlay {
            if let ring {
                RoundedRectangle(cornerRadius: r + 4 * scale, style: .continuous)
                    .stroke(ring, lineWidth: 8 * scale).padding(-4 * scale)
            }
        }
        .contentShape(Rectangle())
    }
}

extension PickTile where Badge == EmptyView {
    init(title: String, art: String, scale: CGFloat, ring: Color?) {
        self.init(title: title, art: art, scale: scale, ring: ring) { EmptyView() }
    }
}

/// The main player's pointer: their buddy, in a ring that fills while they hold still.
struct HandPointer: View {
    let slot: Int
    let progress: Double
    let scale: CGFloat

    var body: some View {
        let s = 88 * scale
        ZStack {
            Circle().fill(Theme.lip).offset(y: 6 * scale)
            Circle().fill(Color.white)
            HoldRing(progress: progress, color: PlayerPalette.color(slot), width: 9 * scale)
            BuddyView(slot: slot, size: s - 25 * scale, border: false)
        }
        .frame(width: s, height: s)
        .allowsHitTesting(false)
    }
}

/// One line of help, on white.
struct HintPill: View {
    let text: String
    let scale: CGFloat

    var body: some View {
        if !text.isEmpty {
            Text(text)
                .font(Theme.font(21 * scale, .heavy))
                .foregroundStyle(Theme.ink)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24 * scale)
                .padding(.vertical, 9 * scale)
                .panel(radius: 24 * scale, depth: 6 * scale)
                .padding(.horizontal, 40 * scale)
        }
    }
}

// MARK: - Who's playing?

/// "Who's playing?" (Kelvin, 2026-12-11): the live room with a tag over everyone in frame, the players found so far
/// along the bottom, and "Let's play!" next to them. The main player holds a hand on it to lock the players and go to
/// the game picker. Only saved players can play; new players are added on the phone first.
struct IdentifyOverlay: View {
    @ObservedObject var engine: GameEngine
    @ObservedObject private var store = ProfileStore.shared
    let scale: CGFloat
    let size: CGSize
    /// Phone only (the TV can't be touched): opens the players page, where new players are added.
    var onPlayers: (() -> Void)?
    @Environment(\.portraitLayout) private var portrait
    @Environment(\.topCutout) private var cutout
    @Environment(\.sideCutout) private var side

    private var team: [Player] { engine.identifyTeam }

    var body: some View {
        ZStack(alignment: .topLeading) {
            // Side by side when there is room, so the hint never covers the tags over people's heads.
            let title = PillBanner(text: "Who’s playing?", size: 42 * scale)
            let hint = HintPill(text: engine.hint, scale: scale)
                .padding(.horizontal, -40 * scale)
                .frame(maxWidth: 600 * scale, alignment: .leading)
            Group {
                if portrait {
                    VStack(alignment: .leading, spacing: 14 * scale) { title; hint }
                        .padding(.trailing, onPlayers == nil ? 0 : 82)
                } else {
                    HStack(spacing: 14 * scale) { title.fixedSize(); hint }
                        // The phone's gear button is in the other corner.
                        .padding(.trailing, onPlayers == nil ? 0 : side + 84)
                }
            }
            .padding(.leading, max(30 * scale, side + 8))
            .padding(.top, portrait ? max(80 * scale, cutout + 8) : 28 * scale)

            seats

            goButton

            if let c = engine.menuCursor {
                HandPointer(slot: engine.pointerSlot, progress: engine.menuHover != nil ? engine.menuHoverProgress : 0, scale: scale)
                    .position(x: c.x * size.width, y: c.y * size.height)
            }
        }
        .frame(width: size.width, height: size.height)
        .animation(Theme.bounce, value: engine.menuHover)
        .animation(Theme.bounce, value: team.map(\.id))
    }

    /// Four places: the players found, in the order they will be locked, then open ones.
    private var seats: some View {
        let left = max(30 * scale, side + 8)
        let w = portrait ? (size.width - 60 * scale - 12 * scale) / 2 : min(212 * scale, (size.width * 0.73 - left - 46 * scale) / 4)
        let cells = ForEach(0..<4, id: \.self) { i in
            if i < team.count {
                SeatCard(slot: team[i].slot, name: team[i].name, width: w, scale: scale)
            } else {
                OpenSeat(title: i == team.count && onPlayers != nil ? (store.profiles.isEmpty ? "Add players" : "New player") : nil,
                         width: w, scale: scale)
                    .onTapGesture { onPlayers?() }
            }
        }
        return Group {
            if portrait {
                LazyVGrid(columns: [GridItem(.fixed(w), spacing: 12 * scale), GridItem(.fixed(w), spacing: 12 * scale)], spacing: 16 * scale) { cells }
                    .frame(width: size.width, height: size.height * 0.845, alignment: .bottom)
            } else {
                HStack(spacing: 12 * scale) { cells }
                    .padding(.leading, left)
                    .padding(.bottom, 30 * scale)
                    .frame(width: size.width, height: size.height, alignment: .bottomLeading)
            }
        }
    }

    private var goButton: some View {
        let r = IdentifyLayout.goRect(portrait: portrait)
        let ready = !team.isEmpty
        let on = ready && engine.menuHover == 0
        return BigButton(title: "Let’s play!", main: true, scale: scale, ring: on ? engine.pointerColor : nil)
            .opacity(ready ? 1 : 0.45)
            .position(x: r.midX * size.width, y: portrait ? r.midY * size.height : size.height - 74 * scale)
            .onTapGesture { engine.lockPlayers() }
    }
}

/// A found player along the bottom of "Who's playing?": buddy, name and a tick.
struct SeatCard: View {
    let slot: Int
    let name: String
    let width: CGFloat
    let scale: CGFloat

    var body: some View {
        HStack(spacing: 10 * scale) {
            BuddyView(slot: slot, size: 56 * scale, border: false)
            VStack(alignment: .leading, spacing: 0) {
                Text(name).font(Theme.font(27 * scale, .black)).foregroundStyle(Theme.ink)
                Text(PlayerPalette.buddy(slot).title).font(Theme.font(17 * scale, .heavy)).foregroundStyle(Theme.soft)
            }
            .lineLimit(1).minimumScaleFactor(0.6)
            Spacer(minLength: 0)
            FoundTick(size: 24 * scale)
        }
        .padding(.horizontal, 12 * scale)
        .frame(width: width, height: 86 * scale)
        .panel(radius: 29 * scale, depth: 8 * scale)
    }
}

/// A free place. On the phone the first one adds a new player.
struct OpenSeat: View {
    let title: String?
    let width: CGFloat
    let scale: CGFloat

    var body: some View {
        HStack(spacing: 10 * scale) {
            Image(systemName: title == nil ? "person.fill" : "plus")
                .font(.system(size: 26 * scale, weight: .black))
                .frame(width: 62 * scale, height: 62 * scale)
                .background(Circle().fill(Theme.well))
            Text(title ?? "Open")
                .font(Theme.font(22 * scale, .black))
                .lineLimit(1).minimumScaleFactor(0.6)
            Spacer(minLength: 0)
        }
        .foregroundStyle(title == nil ? Theme.soft : Theme.ink)
        .padding(.horizontal, 12 * scale)
        .frame(width: width, height: 86 * scale)
        .panel(title == nil ? Color.white.opacity(0.7) : .white, radius: 29 * scale, depth: 8 * scale)
        .contentShape(Rectangle())
    }
}

/// The big rounded button: red for the main thing to do on a screen, white for the others.
struct BigButton: View {
    let title: String
    var symbol: String?
    var main = false
    let scale: CGFloat
    /// The pointing player's color while their hand is on it.
    var ring: Color?

    var body: some View {
        HStack(spacing: 13 * scale) {
            if let symbol { Image(systemName: symbol).font(.system(size: 31 * scale, weight: .black)) }
            Text(title).font(Theme.font(35 * scale, .black)).lineLimit(1)
        }
        .fixedSize()
        .foregroundStyle(main ? Color.white : Theme.ink)
        .padding(.horizontal, 32 * scale)
        .frame(height: 84 * scale)
        .panel(main ? Theme.red : .white, lip: main ? Theme.redLip : Theme.lip, radius: 42 * scale, depth: 8 * scale)
        .overlay {
            if let ring { Capsule().stroke(ring, lineWidth: 8 * scale).padding(-4 * scale) }
        }
        .contentShape(Capsule())
    }
}

// MARK: - Title screen

/// The first screen: the six animals waving from the market stage in front of the giant red camera, the logo, and one
/// thing to press. The camera is off here.
struct TitleOverlay: View {
    @ObservedObject var engine: GameEngine
    @ObservedObject private var store = ProfileStore.shared
    let scale: CGFloat
    let size: CGSize
    @Environment(\.portraitLayout) private var portrait
    @Environment(\.topCutout) private var cutout
    /// Phone-only tap targets (the TV can't be touched).
    var onPlayers: (() -> Void)?
    var onGallery: (() -> Void)?

    /// The TV has no touch: the game starts from the phone.
    private var onTV: Bool { onPlayers == nil }

    var body: some View {
        ZStack {
            Backdrop(name: portrait ? WorldArt.titleTall : WorldArt.title, size: size)
            VStack(spacing: 0) {
                TitleLogo(width: min(size.width * (portrait ? 0.9 : 0.54), size.height * (portrait ? 0.6 : 0.96)))
                    .padding(.top, portrait ? max(110 * scale, cutout + 80) : 28 * scale)
                Spacer(minLength: 0)
                if onTV {
                    PillBanner(text: "Press Play on the phone", size: 34 * scale)
                        .padding(.bottom, 30 * scale)
                } else if portrait {
                    VStack(spacing: 22 * scale) {
                        play
                        HStack(spacing: 16 * scale) { players; gallery }
                    }
                    .padding(.bottom, 70 * scale)
                } else {
                    HStack(spacing: 18 * scale) { players; play; gallery }
                        .padding(.bottom, 30 * scale)
                }
            }
            .frame(width: size.width, height: size.height)
        }
        .frame(width: size.width, height: size.height)
        .clipped()
    }

    private var play: some View {
        Button { engine.startFromTitle() } label: {
            HStack(spacing: 14 * scale) {
                Image(systemName: "play.fill").font(.system(size: 38 * scale, weight: .black))
                Text("Play").font(Theme.font(52 * scale, .black))
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 62 * scale)
            .frame(height: 104 * scale)
            .panel(Theme.red, lip: Theme.redLip, radius: 52 * scale, depth: 10 * scale)
        }
        .buttonStyle(PressButtonStyle())
    }

    private var players: some View {
        Button { onPlayers?() } label: {
            HStack(spacing: -12 * scale) {
                if store.profiles.isEmpty {
                    Text("Add players").font(Theme.font(27 * scale, .black)).foregroundStyle(Theme.ink)
                        .padding(.horizontal, 18 * scale)
                }
                ForEach(store.profiles.prefix(4)) { p in ProfileBubble(profile: p, size: 58 * scale) }
                if store.profiles.count > 4 {
                    Text("+\(store.profiles.count - 4)").font(Theme.font(23 * scale, .black)).foregroundStyle(Theme.ink)
                        .padding(.leading, 20 * scale).padding(.trailing, 6 * scale)
                }
            }
            .padding(.horizontal, 10 * scale)
            .frame(height: 78 * scale)
            .panel(radius: 39 * scale, depth: 8 * scale)
        }
        .buttonStyle(PressButtonStyle())
        .accessibilityLabel("Players")
    }

    private var gallery: some View {
        Button { onGallery?() } label: {
            HStack(spacing: 10 * scale) {
                Image(systemName: "photo.on.rectangle.angled").font(.system(size: 28 * scale, weight: .black))
                Text("Snaps").font(Theme.font(29 * scale, .black))
            }
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 26 * scale)
            .frame(height: 78 * scale)
            .panel(radius: 39 * scale, depth: 8 * scale)
        }
        .buttonStyle(PressButtonStyle())
    }
}

/// Buttons sink a little while a finger is on them.
struct PressButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.95 : 1)
            .animation(.spring(response: 0.2, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

/// "Jom Snap!" in red and yellow with a camera lens for the "o", in one white and ink sticker border. The three
/// layers are drawn one over another from the same layout, so no letter's border covers its neighbor.
struct TitleLogo: View {
    let width: CGFloat

    var body: some View {
        let u = width / 1360
        ZStack {
            layer(u, fill: Theme.ink, border: 31).offset(y: 14 * u)
            layer(u, fill: Theme.ink, border: 31)
            layer(u, fill: .white, border: 17)
            layer(u, fill: nil, border: 0)
        }
        .frame(width: width, height: width * 330 / 1360)
        .accessibilityLabel("Jom Snap!")
    }

    private func layer(_ u: CGFloat, fill: Color?, border: CGFloat) -> some View {
        HStack(alignment: .center, spacing: 6 * u) {
            glyph("J", -6, fill ?? Theme.red, u, border)
            Group {
                if let fill { Circle().fill(fill).padding(-border * u) } else { lens(u) }
            }
            .frame(width: 152 * u, height: 152 * u)
            .offset(y: 26 * u)
            glyph("m", 4, fill ?? Theme.red, u, border)
            Color.clear.frame(width: 44 * u, height: 1)
            glyph("S", -5, fill ?? Theme.sun, u, border)
            glyph("n", 3, fill ?? Theme.sun, u, border)
            glyph("a", -3, fill ?? Theme.sun, u, border)
            glyph("p", 3, fill ?? Theme.sun, u, border)
            glyph("!", 8, fill ?? Theme.sun, u, border)
        }
        .fixedSize()
    }

    private func glyph(_ s: String, _ tilt: Double, _ color: Color, _ u: CGFloat, _ border: CGFloat) -> some View {
        let text = Text(s).font(Theme.font(230 * u, .black)).foregroundColor(color)
        return ZStack {
            // The border is the letter itself, repeated around a circle, so its corners come out round.
            if border > 0 {
                ForEach(0..<16, id: \.self) { k in
                    let a = Double(k) / 16 * 2 * Double.pi
                    text.offset(x: CGFloat(cos(a)) * border * u, y: CGFloat(sin(a)) * border * u)
                }
            }
            text
        }
        .rotationEffect(.degrees(tilt))
    }

    private func lens(_ u: CGFloat) -> some View {
        ZStack {
            Circle().fill(Theme.red)
            LensDot(size: 112 * u)
        }
    }
}

/// "P1", "P2"...: a player's place in the priority order, in their color. P1 runs the game with their hand.
struct PlayerNumberBadge: View {
    let number: Int
    let color: Color
    let scale: CGFloat

    var body: some View {
        Text("P\(number)")
            .font(Theme.font(14 * scale, .black)).foregroundStyle(.white)
            .padding(.horizontal, 7 * scale).padding(.vertical, 2 * scale)
            .background(Capsule().fill(color).overlay(Capsule().stroke(Color.white, lineWidth: 3 * scale)))
    }
}

/// A saved player's round picture.
struct ProfileBubble: View {
    let profile: Profile
    let size: CGFloat
    var opacity: Double = 1

    var body: some View {
        ZStack {
            // Decoded once by the store. A tiny picture would only show as a blur, so the colour and
            // initial stand in for it.
            if let img = ProfileStore.shared.image(for: profile), img.width >= 128 {
                Image(decorative: img, scale: 1).resizable().interpolation(.high).scaledToFill().opacity(opacity)
            } else {
                profile.color.opacity(0.6)
                Text(String(profile.name.prefix(1))).font(Theme.font(size * 0.5, .black)).foregroundStyle(.white)
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .overlay(Circle().stroke(profile.color, lineWidth: max(3, size * 0.07)))
    }
}

