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
                        .environment(\.sideCutout, isTV ? 0 : max(safe.safeAreaInsets.leading, safe.safeAreaInsets.trailing))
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
    @Environment(\.sideCutout) private var side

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
    private var showsRoom: Bool { [Phase.identify, .telegraph, .live, .snapshot, .reveal].contains(engine.phase) }
    private var frozen: Bool { engine.phase == .snapshot || engine.phase == .reveal }

    var body: some View {
        ZStack {
            // The menus and the winner screen have scenes of their own (see phaseOverlay).
            if showsRoom { ZStack {
                background
                if engine.mode.kind == .tugOfWar && !frozen {
                    // The calls matter most here, so they go over everything.
                    overlayCanvas
                    tags
                    shapesLayer
                } else if frozen || engine.mode.kind == .holeInWall {
                    // The lines have to show on the wall, and the points touched on top of what touched them.
                    shapesLayer
                    overlayCanvas
                    lightning
                    tags
                } else {
                    overlayCanvas
                    shapesLayer
                    tags
                }
                if engine.phase == .reveal, let snap = engine.snapshot { revealLabels(snap) }
            }
            .frame(width: world.width, height: world.height)
            .environment(\.visibleWorld, visibleWorld)
            .environment(\.inGameWorld, (frozen ? engine.snapshot?.cutout : engine.cutout) != nil)
            .position(x: size.width / 2, y: size.height / 2)
            .frame(width: size.width, height: size.height)
            .clipped() }
            // Statue Tag: a green border while everyone dances, red while a watcher looks.
            if let freezing = engine.mode.freezing, engine.phase == .telegraph || engine.phase == .live {
                let c = freezing ? Theme.red : Theme.green
                Rectangle().strokeBorder(c, lineWidth: 14 * scale)
                    .allowsHitTesting(false)
            }
            hud
            JomSnapLayer(engine: engine, scale: scale, size: size)
            phaseOverlay
            PausingMeter(engine: engine, scale: scale)
            if engine.isPaused { PausedOverlay(by: engine.pausedBy, scale: scale) }
            snapFlash
            if let toast = engine.toast {
                PillBanner(text: toast, size: 30 * scale, tone: .ink)
                    .frame(maxHeight: .infinity, alignment: .bottom)
                    .padding(.bottom, 30 * scale)
            }
        }
        .frame(width: size.width, height: size.height)
        .environment(\.portraitLayout, portrait)
        .onAppear { if engine.portraitLayout != portrait { engine.portraitLayout = portrait } }
        .onChange(of: portrait) { _, p in engine.portraitLayout = p }
    }

    private var tags: some View { PlayerTagsLayer(engine: engine, size: world, scale: scale) }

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

    /// The room, or the night market with the players in it. "Who's playing?" always shows the room, so people can
    /// see who is found and who is only watching.
    @ViewBuilder private var background: some View {
        if let snap = engine.snapshot, frozen {
            PlayScene(image: snap.image, cutout: snap.cutout, world: snap.world, size: world)
        } else if let img = engine.liveFrame {
            PlayScene(image: img, cutout: engine.phase == .identify ? nil : engine.cutout, world: engine.worldArt, size: world)
        } else {
            Backdrop(name: engine.worldArt, size: world)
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
        case .telegraph, .live:
            return engine.activePlayers.compactMap { p in
                p.pose.map { pose in
                    // In the game world the line comes with the cut-out players, so the two always fit together.
                    let cut = engine.cutout?.outlines[p.id]?.loops
                    return Bones(pose: pose, color: TugTeams.color(p.id, engine.items) ?? p.color, width: 4,
                                 outline: cut ?? outline(engine, p.id, pose))
                }
            }
        case .snapshot, .reveal:
            guard let snap = engine.snapshot else { return [] }
            return snap.poses.map { e in
                let r = snap.results[e.key]
                return Bones(pose: e.value, color: TugTeams.color(e.key, snap.items) ?? PlayerPalette.color(e.key), width: 3,
                             outline: (snap.cutout?.outlines[e.key] ?? snap.outlines[e.key])?.loops ?? [],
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
                        // Faint: Kelvin asked for the body line as well as the skeleton (2026-12-30).
                        ctx.drawLayer { layer in
                            layer.opacity = 0.35
                            SceneDrawer.drawSkeleton(b.pose, color: .white, lineWidth: b.width * 0.7, in: &layer, size: sz)
                        }
                        SceneDrawer.drawOutline(b.outline, color: b.color, lineWidth: SceneDrawer.outlineWidth(sz), in: &ctx, size: sz)
                    }
                    SceneDrawer.drawGlows(b.good, color: Theme.green, radius: 9, in: &ctx, size: sz)
                    SceneDrawer.drawGlows(b.hit, color: Theme.red, radius: 15, in: &ctx, size: sz)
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
                    RevealLabel(result: r, slot: id, scale: scale)
                        .scaleEffect(pop)
                        .position(revealPoint(head, pose: snap.poses[id], rise: rise))
                }
            }
        }
        .frame(width: world.width, height: world.height)
    }

    /// Where a player's points float: above their head, or on the chest when they are too tall for that.
    private func revealPoint(_ head: CGPoint, pose: Pose?, rise: CGFloat) -> CGPoint {
        let v = visibleWorld
        let left = v.minX * world.width + 90 * scale, right = max(left, v.maxX * world.width - 90 * scale)
        // Below the score chips, which stay at the top.
        let top = v.minY * world.height + (portrait ? 270 : 160) * scale
        let over = head.y * world.height - 110 * scale
        let y = over < top ? badgeY(head, pose) * world.height + 60 * scale - rise : max(top, over - rise)
        return CGPoint(x: min(max(head.x * world.width, left), right), y: y)
    }

    // MARK: HUD

    @ViewBuilder private var hud: some View {
        if [Phase.telegraph, .live, .snapshot, .reveal].contains(engine.phase) {
            ZStack(alignment: .top) {
                topBar
                if !engine.banner.isEmpty && !bannerDone {
                    PillBanner(text: engine.banner, size: (engine.phase == .live ? 54 : 40) * scale,
                               tone: engine.phase == .live ? .red : .white)
                        .padding(.top, (portrait ? 190 : 118) * scale)
                        .padding(.horizontal, 40 * scale)
                        .id(engine.banner)
                        .transition(.scale(scale: 0.3).combined(with: .opacity))
                }
                // Getting ready: a bar fills up. Statue Tag has none: the watchers turning are the only warning.
                if engine.phase == .telegraph && engine.mode.freezing == nil {
                    ChunkyBar(value: engine.progress, width: 420 * scale, height: 28 * scale)
                        .frame(maxHeight: .infinity, alignment: .bottom)
                        .padding(.bottom, 44 * scale)
                }
            }
            .frame(width: size.width, height: size.height, alignment: .top)
            .animation(Theme.bounce, value: engine.banner)
        }
    }

    /// While playing, the big banner says its piece and then goes, so it never hides the game: it covered Boss
    /// Battle's boss and the top of Hole in the Wall's holes (Kelvin, 2026-12-11: "Go!" blocked the view).
    /// A new call mid-round ("SWAP!", "NO PEEKING!") shows again. Games with things flying everywhere (Dodge &
    /// Grab) clear it sooner.
    private var bannerDone: Bool {
        guard engine.phase == .live else { return false }
        // Tug of War's calls are in the middle of the screen, where the banner goes.
        if engine.mode.kind == .tugOfWar { return true }
        return engine.clock - engine.bannerAt > (engine.mode.quietLiveHUD ? 1.2 : 2.0)
    }

    @ViewBuilder private var topBar: some View {
        let top = (portrait ? 76 : 28) * scale
        if engine.mode.kind == .tugOfWar, let teams = TugTeams(engine) {
            HStack(alignment: .top) {
                TugTeamPill(team: teams.left, name: "Blue", color: TugTeams.blue, trailing: false, scale: scale)
                Spacer(minLength: 0)
                TugTeamPill(team: teams.right, name: "Red", color: TugTeams.red, trailing: true, scale: scale)
            }
            .padding(.horizontal, max(30 * scale, side + 6)).padding(.top, top)
        } else if portrait {
            VStack(spacing: 14 * scale) { modeCard; scoreChips }
                .frame(maxWidth: .infinity)
                .padding(.top, top)
        } else {
            HStack(alignment: .top) {
                modeCard
                Spacer(minLength: 0)
                scoreChips
            }
            .padding(.horizontal, max(30 * scale, side + 6)).padding(.top, top)
        }
    }

    /// The game's name and the match as a row of dots: filled for rounds played, long and red for this one.
    private var modeCard: some View {
        HStack(spacing: 16 * scale) {
            Text(engine.mode.kind.title)
                .font(Theme.font(25 * scale, .black)).foregroundStyle(Theme.ink)
                .lineLimit(1).fixedSize()
            HStack(spacing: 6 * scale) {
                ForEach(0..<max(1, engine.totalRounds), id: \.self) { k in
                    Capsule()
                        .fill(k == engine.round ? Theme.red : (k < engine.round ? Theme.ink : Theme.track))
                        .frame(width: (k == engine.round ? 26 : 13) * scale, height: 13 * scale)
                }
            }
        }
        .padding(.horizontal, 22 * scale)
        .frame(height: 58 * scale)
        .panel(radius: 29 * scale, depth: 7 * scale)
        .accessibilityLabel("Round \(engine.round + 1) of \(engine.totalRounds)")
    }

    private var scoreChips: some View {
        HStack(spacing: 11 * scale) {
            ForEach(engine.players) { p in
                HStack(spacing: 9 * scale) {
                    BuddyView(slot: p.slot, size: 48 * scale, border: false)
                    Text(p.score.text).font(Theme.font(33 * scale, .black)).foregroundStyle(Theme.ink)
                        .contentTransition(.numericText())
                        .animation(Theme.bounce, value: p.score)
                }
                .padding(.leading, 5 * scale).padding(.trailing, 18 * scale)
                .frame(height: 58 * scale)
                .panel(radius: 29 * scale, depth: 7 * scale)
                .opacity(p.isAway ? 0.5 : 1)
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
                    .environment(\.portraitLayout, portrait)
            case .identify:
                IdentifyOverlay(engine: engine, scale: scale, size: size, onPlayers: onPlayers)
            case .setup:
                StagingOverlay(engine: engine, scale: scale, size: size)
            case .modeIntro:
                ModeIntroCard(engine: engine, scale: scale, size: size)
            case .scoreboard:
                ScoreboardOverlay(engine: engine, scale: scale, size: size)
            case .results:
                ResultsOverlay(engine: engine, scale: scale, size: size)
            default:
                EmptyView()
            }
        }
        .transition(.opacity)
        .animation(Theme.bounce, value: engine.phase)
    }
}

// MARK: - Pieces

/// A player in the game: their animal buddy on their color.
struct AvatarView: View {
    let player: Player
    let size: CGFloat

    var body: some View { BuddyView(slot: player.slot, size: size) }
}

/// A frozen snapshot with its shapes and hit glows, for the gallery and for saving to Photos.
struct SnapshotCard: View {
    let snapshot: Snapshot
    let players: [Player]
    let settings: GameSettings
    /// The points over each head and the game's name in the corner. The points screen has its own.
    var labels = true

    var body: some View {
        GeometryReader { g in
            let u = g.size.height / 720
            ZStack(alignment: .bottomLeading) {
                PlayScene(image: snapshot.image, cutout: snapshot.cutout, world: snapshot.world, size: g.size)
                ShapesLayer(items: snapshot.items, size: g.size, scale: u, time: 0, frozen: true)
                    .environment(\.inGameWorld, snapshot.cutout != nil)
                Canvas { ctx, sz in
                    for (id, pose) in snapshot.poses {
                        let line = (snapshot.cutout?.outlines[id] ?? snapshot.outlines[id])?.loops ?? []
                        let color = TugTeams.color(id, snapshot.items) ?? PlayerPalette.color(id)
                        if line.isEmpty {
                            SceneDrawer.drawSkeleton(pose, color: color, lineWidth: max(1.5, sz.height / 240), in: &ctx, size: sz)
                        }
                        SceneDrawer.drawOutline(line, color: color, lineWidth: SceneDrawer.outlineWidth(sz), in: &ctx, size: sz)
                        if let r = snapshot.results[id] {
                            SceneDrawer.drawGlows(r.goodPoints, color: Theme.green, radius: sz.height / 80, in: &ctx, size: sz)
                            SceneDrawer.drawGlows(r.hitPoints, color: Theme.red, radius: sz.height / 48, in: &ctx, size: sz)
                        }
                    }
                }
                if labels {
                    ForEach(Array(snapshot.results.keys.sorted()), id: \.self) { id in
                        if let r = snapshot.results[id], let pose = snapshot.poses[id], let head = pose.head {
                            let over = head.y * g.size.height - 100 * u
                            PointsPop(points: r.total, slot: id, size: 44 * u)
                                .position(x: head.x * g.size.width, y: over < 34 * u ? badgeY(head, pose) * g.size.height : over)
                        }
                    }
                    PillBanner(text: "Jom Snap! · \(snapshot.title)", size: 24 * u)
                        .padding(18 * u)
                }
            }
        }
        .aspectRatio(CGFloat(snapshot.image.width) / CGFloat(max(1, snapshot.image.height)), contentMode: .fit)
    }
}

/// A round's points (out of 10) popping up at a player, on their color.
struct PointsPop: View {
    let points: Points
    let slot: Int
    let size: CGFloat

    var body: some View {
        Text(points.text)
            .font(Theme.font(size, .black))
            .foregroundStyle(points < 0 ? Color.white : PlayerPalette.text(slot))
            .padding(.horizontal, size * 0.42)
            .frame(height: size * 1.24)
            .panel(points < 0 ? Theme.red : PlayerPalette.color(slot), radius: size * 0.44, depth: size * 0.12)
            .rotationEffect(.degrees(-5))
            .fixedSize()
    }
}

/// The points and note that float up from a player at the reveal. Its own view so the Swift type checker
/// (Xcode 26) doesn't time out on one big expression.
struct RevealLabel: View {
    let result: RoundResult
    let slot: Int
    let scale: CGFloat

    var body: some View {
        VStack(spacing: 10 * scale) {
            PointsPop(points: result.total, slot: slot, size: 58 * scale)
            Text(result.note)
                .font(Theme.font(22 * scale, .black))
                .foregroundStyle(Theme.ink)
                .fixedSize()
                .padding(.horizontal, 16 * scale)
                .frame(height: 36 * scale)
                .panel(radius: 18 * scale, depth: 4 * scale)
        }
    }
}

/// The middle of a player's chest (0...1): where a label goes when it doesn't fit over the head.
private func badgeY(_ head: CGPoint, _ pose: Pose?) -> CGFloat {
    let h = pose?.height ?? 0.5
    return (pose?.shoulderMid?.y ?? head.y + 0.12 * h) + 0.13 * h
}

/// Each player's buddy and name floating above their head, so everyone can see who is who.
struct PlayerTagsLayer: View {
    @ObservedObject var engine: GameEngine
    let size: CGSize
    let scale: CGFloat
    /// The part of the camera world on the screen.
    @Environment(\.visibleWorld) private var onScreen
    @Environment(\.portraitLayout) private var portrait

    private var visible: Bool { [Phase.identify, .telegraph, .live].contains(engine.phase) }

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
                PlayerTag(player: p, scale: scale)
            case .extra:
                PlayerTag(player: p, scale: scale).opacity(0.45)
            case .checking:
                UnknownTag(text: "Looking...", scale: scale)
            case .unknown:
                UnknownTag(text: "Watching", scale: scale)
            }
        } else {
            PlayerTag(player: p, tally: tally(p), scale: scale)
        }
    }

    /// Round points so far, in games that score as they go (Statue Tag's dance points).
    private func tally(_ p: Player) -> Points? {
        guard engine.phase == .telegraph || engine.phase == .live else { return nil }
        return engine.mode.tally[p.id]
    }

    private func tagPoint(_ head: CGPoint, pose: Pose?) -> CGPoint {
        // Above the head by about a head's height, kept on the screen: a screen wider than the camera (the
        // phone, the Duo) crops the top of the camera world, and tags up there were cut off.
        let lift = max(70 * scale, (pose?.height ?? 0.5) * size.height * 0.16)
        // Below the game's name and the scores while playing.
        let bar: CGFloat = engine.phase == .identify ? 60 : (portrait ? 250 : 128)
        let top = onScreen.minY * size.height + bar * scale
        let left = onScreen.minX * size.width + 50 * scale
        let right = max(left, onScreen.maxX * size.width - 50 * scale)
        // No room over a tall player's head: on the chest like a badge, never over the face.
        var y = head.y * size.height - lift
        if y < top { y = badgeY(head, pose) * size.height }
        return CGPoint(x: min(max(head.x * size.width, left), right), y: max(top, y))
    }
}

/// A player's buddy and name on their color.
/// No crown on the main player: kids took it for the winner (Kelvin, 2026-12-11).
struct PlayerTag: View {
    let player: Player
    /// Round points so far, beside the name, in games that score as they go.
    var tally: Points? = nil
    let scale: CGFloat

    var body: some View {
        HStack(spacing: 8 * scale) {
            BuddyView(slot: player.slot, size: 41 * scale)
            Text(player.name)
                .font(Theme.font(24 * scale, .black))
                .lineLimit(1)
            if let tally {
                Text(tally.text)
                    .font(Theme.font(24 * scale, .black))
                    .foregroundStyle(Theme.ink)
                    .contentTransition(.numericText())
                    .padding(.horizontal, 11 * scale)
                    .frame(minWidth: 34 * scale, minHeight: 34 * scale)
                    .background(Capsule().fill(Color.white))
            }
        }
        .foregroundStyle(PlayerPalette.text(player.slot))
        .padding(.leading, 4 * scale)
        .padding(.trailing, (tally == nil ? 17 : 8) * scale)
        .frame(height: 49 * scale)
        .background(Capsule().fill(player.color))
        .fixedSize()
        // The whole tag springs when the points change: with only the chip animated it slid over the name
        // ("Sofi1.7") while the tag was still growing.
        .animation(.spring(response: 0.3, dampingFraction: 0.6), value: tally)
    }
}

/// The green tick on a found player ("Who's playing?").
struct FoundTick: View {
    let size: CGFloat

    var body: some View {
        Image(systemName: "checkmark")
            .font(.system(size: size * 0.5, weight: .black))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(Circle().fill(Theme.green))
    }
}

/// Over someone on "Who's playing?" who isn't a saved player (or whose face hasn't been seen clearly yet).
/// Plain white, so it never looks like a player.
struct UnknownTag: View {
    let text: String
    let scale: CGFloat

    var body: some View {
        Text(text)
            .font(Theme.font(20 * scale, .heavy))
            .foregroundStyle(Theme.soft)
            .padding(.horizontal, 17 * scale)
            .frame(height: 36 * scale)
            .background(Capsule().fill(Color.white))
            .fixedSize()
    }
}

/// A grey circle with a "?": someone who isn't a saved player.
struct UnknownBubble: View {
    let size: CGFloat

    var body: some View {
        Text("?")
            .font(Theme.font(size * 0.58, .black))
            .foregroundStyle(Theme.soft)
            .frame(width: size, height: size)
            .background(Circle().fill(Theme.track))
    }
}
