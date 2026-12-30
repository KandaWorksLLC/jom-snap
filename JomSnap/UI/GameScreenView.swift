import SwiftUI

/// The game as shown on the TV (or on the phone when no TV is connected). Fills any screen shape.
struct GameScreenView: View {
    @ObservedObject var engine: GameEngine
    var isTV: Bool
    var boost: CGFloat = 1
    /// Tap targets that only exist on the phone (the TV can't be touched).
    var onPlayers: (() -> Void)?
    var onGallery: (() -> Void)?

    var body: some View {
        // The outer reader still sees the safe area, so the game knows how far a Dynamic Island or notch
        // reaches down when the phone is upright, while the game itself fills the whole screen.
        GeometryReader { safe in
            ZStack {
                Color.black.ignoresSafeArea()
                GeometryReader { geo in
                    GameCanvas(engine: engine, size: geo.size, boost: boost, onPlayers: onPlayers, onGallery: onGallery)
                        .environment(\.topCutout, isTV ? 0 : safe.safeAreaInsets.top)
                        .onAppear { reportAspect(geo.size) }
                        .onChange(of: geo.size) { _, s in reportAspect(s) }
                        .onChange(of: engine.tvConnected) { _, _ in reportAspect(geo.size) }
                }
                .clipped()
            }
            .ignoresSafeArea()
        }
        .statusBarHidden()
    }

    /// The hand pointer is judged against the screen the players are watching: the TV when there is one.
    private func reportAspect(_ s: CGSize) {
        guard s.height > 0, isTV || !engine.tvConnected || engine.settings.tabletop else { return }
        let a = s.width / s.height
        if abs(engine.viewAspect - a) > 0.001 { engine.viewAspect = a }
    }
}

struct GameCanvas: View {
    @ObservedObject var engine: GameEngine
    let size: CGSize
    var boost: CGFloat = 1
    var onPlayers: (() -> Void)?
    var onGallery: (() -> Void)?

    private var portrait: Bool { size.height > size.width }
    /// UI scale so text and panels fit whatever the screen shape is (designed at 1280×720, or 760×1280 upright).
    private var scale: CGFloat {
        portrait ? max(0.3, min(size.width / 760, size.height / 1280))
                 : max(0.3, min(size.width / 1280, size.height / 720)) * boost
    }
    /// The camera world in the camera image's own shape, scaled to fill the screen (edges may be cropped).
    private var world: CGSize {
        let a = max(0.2, engine.frameAspect)
        let h = max(size.height, size.width / a)
        return CGSize(width: h * a, height: h)
    }

    /// The part of the world on screen, normalized (the world is centered on the screen).
    private var visibleWorld: CGRect {
        let w = world
        guard w.width > 0, w.height > 0 else { return CGRect(x: 0, y: 0, width: 1, height: 1) }
        let vw = min(1, size.width / w.width), vh = min(1, size.height / w.height)
        return CGRect(x: (1 - vw) / 2, y: (1 - vh) / 2, width: vw, height: vh)
    }
    private var frozen: Bool { engine.phase == .snapshot || engine.phase == .reveal }

    var body: some View {
        ZStack {
            ZStack {
                background
                shapesLayer
                overlayCanvas
                lightning
                PlayerTagsLayer(engine: engine, size: world, scale: scale)
                if engine.phase == .reveal, let snap = engine.snapshot { revealLabels(snap) }
            }
            .frame(width: world.width, height: world.height)
            .environment(\.visibleWorld, visibleWorld)
            .position(x: size.width / 2, y: size.height / 2)
            .frame(width: size.width, height: size.height)
            .clipped()
            // Statue Tag: a green border while everyone dances, red while a watcher looks.
            if let freezing = engine.mode.freezing, engine.phase == .telegraph || engine.phase == .live {
                let c = freezing ? Color(red: 1, green: 0.23, blue: 0.3) : Color(red: 0.2, green: 0.9, blue: 0.45)
                Rectangle().strokeBorder(c, lineWidth: 18 * scale)
                    .shadow(color: c, radius: 30 * scale)
                    .allowsHitTesting(false)
            }
            hud
            JomSnapLayer(engine: engine, scale: scale, size: size)
            phaseOverlay
            PausingMeter(engine: engine, scale: scale)
            if engine.isPaused { PausedOverlay(by: engine.pausedBy, scale: scale) }
            snapFlash
            if let toast = engine.toast {
                Text(toast)
                    .font(.system(size: 34 * scale, weight: .heavy, design: .rounded))
                    .padding(.horizontal, 24 * scale).padding(.vertical, 12 * scale)
                    .background(Capsule().fill(Color.black.opacity(0.7)))
                    .foregroundStyle(.white)
                    .frame(maxHeight: .infinity, alignment: .bottom)
                    .padding(.bottom, 30 * scale)
            }
        }
        .frame(width: size.width, height: size.height)
        .environment(\.portraitLayout, portrait)
        .onAppear { if engine.portraitLayout != portrait { engine.portraitLayout = portrait } }
        .onChange(of: portrait) { _, p in engine.portraitLayout = p }
    }

    /// The SNAP! moment on the whole screen: the camera shutter, or Boss Battle's lightning flash.
    @ViewBuilder private var snapFlash: some View {
        let since = engine.clock - engine.snapAt
        if since >= 0 {
            if engine.mode.kind.thunderSnap {
                if since < StormFlash.length { StormFlash(t: since) }
            } else if since < ShutterFlash.length {
                ShutterFlash(t: since)
            }
        }
    }

    /// Boss Battle: the lightning bolts of the snap, in the camera world.
    @ViewBuilder private var lightning: some View {
        let since = engine.clock - engine.snapAt
        if engine.mode.kind.thunderSnap, frozen, since >= 0, since < LightningLayer.length, let snap = engine.snapshot {
            LightningLayer(items: snap.items, t: since)
                .frame(width: world.width, height: world.height)
        }
    }

    @ViewBuilder private var background: some View {
        if let img = (frozen ? engine.snapshot?.image : nil) ?? engine.liveFrame {
            Image(decorative: img, scale: 1)
                .resizable()
                .aspectRatio(contentMode: .fill)
                .frame(width: world.width, height: world.height)
                .clipped()
                // The results screen keeps the camera bright, like staging, so everyone sees themselves.
                .overlay(Color.black.opacity([Phase.scoreboard, .modeIntro].contains(engine.phase) ? 0.5
                                             : (engine.phase == .results ? 0.15 : 0.05)))
        } else {
            LinearGradient(colors: [Color(red: 1, green: 0.25, blue: 0.55), Color(red: 1, green: 0.62, blue: 0.15)],
                           startPoint: .top, endPoint: .bottom)
        }
    }

    /// Shapes for the current beat. Drawn as SwiftUI views so they update every frame.
    private var shapeItems: [DrawItem] {
        switch engine.phase {
        case .telegraph, .live: return engine.items
        case .snapshot, .reveal: return engine.snapshot?.items ?? []
        default: return []
        }
    }

    private var shapesLayer: some View {
        ShapesLayer(items: shapeItems, size: world, scale: scale, time: engine.elapsed + engine.phaseStart,
                    frozen: engine.phase == .snapshot || engine.phase == .reveal)
    }

    /// One skeleton to draw, with its snapshot glows.
    private struct Bones {
        let pose: Pose
        let color: Color
        let width: CGFloat
        /// The line around the body, when there is a recent one. The skeleton then steps back.
        var outline: [[CGPoint]] = []
        var good: [CGPoint] = []
        var hit: [CGPoint] = []
    }

    /// The newest outline, moved along with the body. Dropped when it's too far off to be this body.
    private static func outline(_ engine: GameEngine, _ id: Int, _ pose: Pose) -> [[CGPoint]] {
        guard let o = engine.outlines[id],
              hypot(o.center.x - pose.center.x, o.center.y - pose.center.y) < pose.height * 0.2 else { return [] }
        return o.shifted(to: pose.center)
    }

    /// The skeletons and outlines to draw right now.
    private static func bones(_ engine: GameEngine) -> [Bones] {
        switch engine.phase {
        case .identify:
            // Saved players in their colors; anyone not (yet) recognized in plain white.
            return engine.players.compactMap { p in
                p.pose.map { Bones(pose: $0, color: p.profileID != nil ? p.color : Color.white.opacity(0.6), width: 3, outline: outline(engine, p.id, $0)) }
            }
        case .setup, .results:
            return engine.players.compactMap { p in p.pose.map { Bones(pose: $0, color: p.color, width: 3, outline: outline(engine, p.id, $0)) } }
        case .telegraph, .live:
            return engine.activePlayers.compactMap { p in p.pose.map { Bones(pose: $0, color: p.color, width: 4, outline: outline(engine, p.id, $0)) } }
        case .snapshot, .reveal:
            guard let snap = engine.snapshot else { return [] }
            return snap.poses.map { e in
                let r = snap.results[e.key]
                return Bones(pose: e.value, color: PlayerPalette.color(e.key), width: 3, outline: snap.outlines[e.key]?.loops ?? [],
                             good: r?.goodPoints ?? [], hit: r?.hitPoints ?? [])
            }
        default:
            return []
        }
    }

    private var overlayCanvas: some View {
        let engine = self.engine
        // Poses arrive at the camera's 30 frames a second, so drawing faster would only cost battery.
        return TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { _ in
            // Gathered here, outside the canvas, on purpose: a canvas that only holds the engine looks
            // unchanged to SwiftUI, so it kept showing an old frame (the results screen showed the
            // staging pose, or no skeletons at all).
            let list = Self.bones(engine)
            Canvas { ctx, sz in
                for b in list {
                    if b.outline.isEmpty {
                        SceneDrawer.drawSkeleton(b.pose, color: b.color, lineWidth: b.width, in: &ctx, size: sz)
                    } else {
                        ctx.drawLayer { layer in
                            layer.opacity = 0.4
                            SceneDrawer.drawSkeleton(b.pose, color: b.color, lineWidth: b.width * 0.75, in: &layer, size: sz)
                        }
                        SceneDrawer.drawOutline(b.outline, color: b.color, lineWidth: max(3, sz.height / 170), in: &ctx, size: sz)
                    }
                    SceneDrawer.drawGlows(b.good, color: .green, radius: 9, in: &ctx, size: sz)
                    SceneDrawer.drawGlows(b.hit, color: .red, radius: 15, in: &ctx, size: sz)
                }
            }
        }
        .frame(width: world.width, height: world.height)
        .allowsHitTesting(false)
    }

    private func revealLabels(_ snap: Snapshot) -> some View {
        let rise = CGFloat(min(1, engine.elapsed / 1.2)) * 60 * scale
        let pop = 0.6 + 0.4 * min(1, engine.elapsed / 0.35)
        let ids = Array(snap.results.keys.sorted())
        return ZStack {
            ForEach(ids, id: \.self) { id in
                if let r = snap.results[id], let head = snap.poses[id]?.head {
                    RevealLabel(result: r, scale: scale)
                        .scaleEffect(pop)
                        .position(revealPoint(head, rise: rise))
                }
            }
        }
        .frame(width: world.width, height: world.height)
    }

    /// Where a player's points float: above their head, kept on screen.
    private func revealPoint(_ head: CGPoint, rise: CGFloat) -> CGPoint {
        let x = head.x * world.width
        let y = max(60 * scale, head.y * world.height - 90 * scale) - rise
        return CGPoint(x: x, y: y)
    }

    // MARK: HUD

    private var topBarLayout: AnyLayout {
        portrait ? AnyLayout(VStackLayout(spacing: 10 * scale)) : AnyLayout(HStackLayout(alignment: .top))
    }

    @ViewBuilder private var hud: some View {
        if [Phase.telegraph, .live, .snapshot, .reveal].contains(engine.phase) {
            VStack(spacing: 0) {
                topBar
                if !engine.banner.isEmpty && !bannerDone {
                    PillBanner(text: engine.banner, size: (engine.phase == .live ? 64 : 38) * scale,
                               fill: engine.phase == .live ? LinearGradient(colors: engine.mode.kind.colors, startPoint: .leading, endPoint: .trailing) : Theme.sky)
                        // Pulses up to full size and no further, and stays straight, so the text stays sharp.
                        .scaleEffect(engine.phase == .live ? 0.95 + 0.05 * CGFloat(sin(engine.elapsed * 9)) : 1)
                        .padding(.top, 10 * scale)
                        .id(engine.banner)
                        .transition(.scale(scale: 0.3).combined(with: .opacity))
                }
                Spacer()
                // Getting ready: a bar fills up. Statue Tag has none: the watchers turning are the only warning.
                if engine.phase == .telegraph && engine.mode.freezing == nil {
                    ChunkyBar(value: engine.progress, width: 460 * scale, height: 30 * scale)
                        .padding(.bottom, 36 * scale)
                }
            }
            .animation(Theme.bounce, value: engine.banner)
        }
    }

    /// While playing, the big banner says its piece and then goes, so it never hides the game: it covered Boss
    /// Battle's boss and the top of Hole in the Wall's holes (Kelvin, 2026-12-11: "Go!" blocked the view).
    /// A new call mid-round ("SWAP!", "NO PEEKING!") shows again. Games with things flying everywhere (Dodge &
    /// Grab) clear it sooner.
    private var bannerDone: Bool {
        guard engine.phase == .live else { return false }
        return engine.clock - engine.bannerAt > (engine.mode.quietLiveHUD ? 1.2 : 2.0)
    }

    private var topBar: some View {
        topBarLayout {
            modeCard
            if !portrait { Spacer() }
            scoreChips
        }
        .padding(.horizontal, 28 * scale).padding(.top, 16 * scale)
    }

    private var modeCard: some View {
        HStack(spacing: 10 * scale) {
            Image(systemName: engine.mode.kind.symbol)
                .font(.system(size: 22 * scale, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 42 * scale, height: 42 * scale)
                .background(Circle().fill(LinearGradient(colors: engine.mode.kind.colors, startPoint: .top, endPoint: .bottom)))
            VStack(alignment: .leading, spacing: 0) {
                Text(engine.modeTitle).font(Theme.font(20 * scale, .black))
                Text("Round \(engine.round + 1) of \(engine.totalRounds)").font(Theme.font(15 * scale, .bold)).opacity(0.7)
            }
            .foregroundStyle(Theme.navy)
        }
        .padding(.leading, 6 * scale).padding(.trailing, 18 * scale).padding(.vertical, 6 * scale)
        .partyCard(radius: 30 * scale, scale: scale)
    }

    private var scoreChips: some View {
        HStack(spacing: 8 * scale) {
            ForEach(engine.players) { p in
                HStack(spacing: 6 * scale) {
                    AvatarView(player: p, size: 40 * scale)
                    Text("\(p.score)").font(Theme.font(24 * scale, .black)).foregroundStyle(Theme.navy)
                        .contentTransition(.numericText())
                }
                .padding(.leading, 4 * scale).padding(.trailing, 12 * scale).padding(.vertical, 4 * scale)
                .partyCard(p.color, radius: 26 * scale, scale: scale * 0.6)
                .opacity(p.isAway ? 0.45 : 1)
            }
        }
    }

    // MARK: Phase screens

    @ViewBuilder private var phaseOverlay: some View {
        Group {
            switch engine.phase {
            case .needsCamera:
                MessageCard(scale: scale, title: "Camera access needed",
                            text: "Jom Snap! needs the camera to see players. Turn it on in Settings > Privacy & Security > Camera > Jom Snap!.")
            case .title:
                TitleOverlay(engine: engine, scale: scale, size: size, onPlayers: onPlayers, onGallery: onGallery)
            case .identify:
                IdentifyOverlay(engine: engine, scale: scale, size: size, onPlayers: onPlayers)
            case .setup:
                StagingOverlay(engine: engine, scale: scale, size: size)
            case .modeIntro:
                ModeIntroCard(engine: engine, scale: scale, size: size)
            case .scoreboard:
                ScoreboardOverlay(engine: engine, scale: scale, maxWidth: size.width * 0.94, title: "Round \(engine.round + 1) of \(engine.totalRounds)")
            case .results:
                ResultsOverlay(engine: engine, scale: scale, size: size)
            default:
                EmptyView()
            }
        }
        .transition(.scale(scale: 0.85).combined(with: .opacity))
        .animation(Theme.bounce, value: engine.phase)
    }
}

// MARK: - Pieces

struct AvatarView: View {
    let player: Player
    let size: CGFloat

    var body: some View {
        ZStack {
            Circle().fill(player.color.opacity(0.35))
            // A face picture under 128 px would show as a blur on the TV; the colour and initial are crisper.
            if let a = player.avatar, a.width >= 128 {
                Image(decorative: a, scale: 1).resizable().interpolation(.high).scaledToFill()
            } else {
                Text(player.avatar == nil ? player.name : String(player.name.prefix(1)))
                    .font(.system(size: size * (player.avatar == nil ? 0.36 : 0.5), weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .overlay(Circle().stroke(player.color, lineWidth: max(2, size * 0.07)))
    }
}

/// A frozen snapshot with its shapes and hit glows, for the gallery and for saving to Photos.
struct SnapshotCard: View {
    let snapshot: Snapshot
    let players: [Player]
    let settings: GameSettings

    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .bottomLeading) {
                Image(decorative: snapshot.image, scale: 1).resizable().aspectRatio(contentMode: .fill)
                    .frame(width: g.size.width, height: g.size.height).clipped()
                ShapesLayer(items: snapshot.items, size: g.size, scale: g.size.height / 720, time: 0, frozen: true)
                Canvas { ctx, sz in
                    for (id, pose) in snapshot.poses {
                        let line = snapshot.outlines[id]?.loops ?? []
                        ctx.drawLayer { layer in
                            layer.opacity = line.isEmpty ? 1 : 0.4
                            SceneDrawer.drawSkeleton(pose, color: PlayerPalette.color(id), lineWidth: max(1.5, sz.height / 240), in: &layer, size: sz)
                        }
                        SceneDrawer.drawOutline(line, color: PlayerPalette.color(id), lineWidth: max(2, sz.height / 170), in: &ctx, size: sz)
                        if let r = snapshot.results[id] {
                            SceneDrawer.drawGlows(r.goodPoints, color: .green, radius: sz.height / 80, in: &ctx, size: sz)
                            SceneDrawer.drawGlows(r.hitPoints, color: .red, radius: sz.height / 48, in: &ctx, size: sz)
                        }
                    }
                }
                ForEach(Array(snapshot.results.keys.sorted()), id: \.self) { id in
                    if let r = snapshot.results[id], let head = snapshot.poses[id]?.head {
                        Text(r.total > 0 ? "+\(r.total)" : "\(r.total)")
                            .font(.system(size: g.size.height / 11, weight: .black, design: .rounded))
                            .foregroundStyle(r.total >= 0 ? Color.green : Color.red)
                            .shadow(color: .black, radius: 3)
                            .position(x: head.x * g.size.width, y: max(g.size.height / 12, head.y * g.size.height - g.size.height / 9))
                    }
                }
                Text("Jom Snap! · \(snapshot.title)")
                    .font(.system(size: g.size.height / 26, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(g.size.height / 60)
                    .background(Color.black.opacity(0.5))
            }
        }
        .aspectRatio(CGFloat(snapshot.image.width) / CGFloat(max(1, snapshot.image.height)), contentMode: .fit)
    }
}

/// The points and note that float up from a player at the reveal. Its own view so the Swift type checker
/// (Xcode 26) doesn't time out on one big expression.
struct RevealLabel: View {
    let result: RoundResult
    let scale: CGFloat

    private var points: String { result.total > 0 ? "+\(result.total)" : "\(result.total)" }
    private var color: Color { result.total >= 0 ? Theme.mint : Theme.coral }

    var body: some View {
        VStack(spacing: 2 * scale) {
            Text(points)
                .font(Theme.font(70 * scale, .black))
                .foregroundStyle(color)
                .outlined(.white, width: 3 * scale)
            Text(result.note)
                .font(Theme.font(22 * scale, .heavy))
                .foregroundStyle(Theme.navy)
                .padding(.horizontal, 12 * scale)
                .padding(.vertical, 4 * scale)
                .background(Capsule().fill(Color.white))
        }
    }
}

/// Each player's profile picture and name floating above their head, so everyone can see who is who.
struct PlayerTagsLayer: View {
    @ObservedObject var engine: GameEngine
    let size: CGSize
    let scale: CGFloat
    /// The part of the camera world on the screen.
    @Environment(\.visibleWorld) private var onScreen

    private var visible: Bool { [Phase.identify, .setup, .modeIntro, .telegraph, .live, .results].contains(engine.phase) }

    var body: some View {
        ZStack {
            if visible {
                ForEach(engine.players.filter { !$0.isAway }) { p in
                    if let head = p.pose?.head {
                        tag(p).position(tagPoint(head, pose: p.pose))
                    }
                }
            }
        }
        .frame(width: size.width, height: size.height)
        .allowsHitTesting(false)
    }

    /// On "Who's playing?" everyone in frame gets a tag saying where they stand; elsewhere only players are
    /// in the list. See-through on the screens with the live camera.
    @ViewBuilder private func tag(_ p: Player) -> some View {
        if engine.phase == .identify {
            switch engine.seat(p) {
            case .found:
                PlayerTag(player: p, found: true, scale: scale).opacity(0.85)
            case .extra:
                PlayerTag(player: p, scale: scale).opacity(0.45)
            case .checking:
                UnknownTag(text: "Checking...", scale: scale).opacity(0.8)
            case .unknown:
                UnknownTag(text: "Not a player yet", scale: scale).opacity(0.8)
            }
        } else {
            PlayerTag(player: p, tally: tally(p), scale: scale)
                .opacity(engine.phase == .setup || engine.phase == .results ? 0.7 : 1)
        }
    }

    /// Round points so far, in games that score as they go (Statue Tag's dance points).
    private func tally(_ p: Player) -> Int? {
        guard engine.phase == .telegraph || engine.phase == .live else { return nil }
        return engine.mode.tally[p.id]
    }

    private func tagPoint(_ head: CGPoint, pose: Pose?) -> CGPoint {
        // Above the head by about a head's height, kept on the screen: a screen wider than the camera (the
        // phone, the Duo) crops the top of the camera world, and tags up there were cut off.
        let lift = max(70 * scale, (pose?.height ?? 0.5) * size.height * 0.16)
        let top = onScreen.minY * size.height + 60 * scale
        let left = onScreen.minX * size.width + 50 * scale
        let right = max(left, onScreen.maxX * size.width - 50 * scale)
        return CGPoint(x: min(max(head.x * size.width, left), right), y: max(top, head.y * size.height - lift))
    }
}

/// No crown on the main player: kids took it for the winner (Kelvin, 2026-12-11).
struct PlayerTag: View {
    let player: Player
    /// On "Who's playing?": a green tick on the picture once the player is found.
    var found = false
    /// Round points so far, beside the picture, in games that score as they go.
    var tally: Int? = nil
    let scale: CGFloat

    var body: some View {
        VStack(spacing: 2 * scale) {
            AvatarView(player: player, size: 58 * scale)
                .overlay(alignment: .bottomTrailing) {
                    if found { FoundTick(size: 24 * scale).offset(x: 6 * scale, y: 2 * scale) }
                }
                .overlay(alignment: .trailing) {
                    if let tally { tallyChip(tally).offset(x: 52 * scale) }
                }
            Text(player.name)
                .font(Theme.font(17 * scale, .black))
                .foregroundStyle(.white)
                .lineLimit(1)
                .padding(.horizontal, 10 * scale)
                .padding(.vertical, 2 * scale)
                .background(Capsule().fill(player.color))
        }
        .shadow(color: Theme.navy.opacity(0.4), radius: 0, x: 0, y: 3 * scale)
    }

    private func tallyChip(_ n: Int) -> some View {
        HStack(spacing: 3 * scale) {
            Image(systemName: "star.fill").font(.system(size: 15 * scale, weight: .black)).foregroundStyle(Theme.sun)
            Text("\(n)").font(Theme.font(22 * scale, .black)).foregroundStyle(Theme.navy)
                .contentTransition(.numericText())
        }
        .padding(.horizontal, 9 * scale).padding(.vertical, 3 * scale)
        .background(Capsule().fill(Color.white))
        .overlay(Capsule().stroke(player.color, lineWidth: 3 * scale))
        .fixedSize()
        .animation(.spring(response: 0.3, dampingFraction: 0.6), value: n)
    }
}

/// The green tick on a found player's picture ("Who's playing?").
struct FoundTick: View {
    let size: CGFloat

    var body: some View {
        Image(systemName: "checkmark")
            .font(.system(size: size * 0.55, weight: .black))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(Circle().fill(Theme.mint))
            .overlay(Circle().stroke(Color.white, lineWidth: max(1.5, size * 0.1)))
    }
}

/// Over someone on "Who's playing?" who isn't a saved player (or whose face hasn't been seen clearly yet).
/// Grey, so it never looks like a player.
struct UnknownTag: View {
    let text: String
    let scale: CGFloat

    var body: some View {
        VStack(spacing: 2 * scale) {
            UnknownBubble(size: 58 * scale)
            Text(text)
                .font(Theme.font(15 * scale, .black))
                .foregroundStyle(.white)
                .lineLimit(1)
                .padding(.horizontal, 10 * scale)
                .padding(.vertical, 2 * scale)
                .background(Capsule().fill(Color.gray.opacity(0.85)))
        }
        .shadow(color: Theme.navy.opacity(0.4), radius: 0, x: 0, y: 3 * scale)
    }
}

/// A grey circle with a "?": someone who isn't a saved player.
struct UnknownBubble: View {
    let size: CGFloat

    var body: some View {
        Text("?")
            .font(Theme.font(size * 0.58, .black))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(Circle().fill(Color.gray.opacity(0.55)))
            .overlay(Circle().stroke(Color.white, lineWidth: max(2, size * 0.07)))
    }
}
