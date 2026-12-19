import SwiftUI

/// The game as shown on the TV (or on the phone when no TV is connected). Fills any screen shape.
struct GameScreenView: View {
    @ObservedObject var engine: GameEngine
    var isTV: Bool
    var boost: CGFloat = 1

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            GeometryReader { geo in
                GameCanvas(engine: engine, size: geo.size, boost: boost)
                    .onAppear { engine.noteDisplaySize(geo.size, isTV: isTV) }
                    .onChange(of: geo.size) { _, newSize in engine.noteDisplaySize(newSize, isTV: isTV) }
            }
            .clipped()
        }
        .ignoresSafeArea()
        .statusBarHidden()
    }
}

struct GameCanvas: View {
    @ObservedObject var engine: GameEngine
    let size: CGSize
    var boost: CGFloat = 1

    /// UI scale so text and panels fit whatever the screen shape is.
    private var scale: CGFloat { max(0.3, min(size.width / 1280, size.height / 720)) * boost }
    /// The camera world in the camera image's own shape, letterbox-fitted inside the screen
    /// so everything that can score is visible; the party gradient fills the bars.
    private var world: CGSize {
        let a = max(0.2, engine.frameAspect)
        let w = min(size.width, size.height * a)
        return CGSize(width: w, height: w / a)
    }
    private var frozen: Bool { engine.phase == .snapshot || engine.phase == .reveal }

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 1, green: 0.25, blue: 0.55), Color(red: 1, green: 0.62, blue: 0.15)],
                           startPoint: .top, endPoint: .bottom)
                .frame(width: size.width, height: size.height)
            ZStack {
                background
                shapesLayer
                overlayCanvas
                if engine.phase == .reveal, let snap = engine.snapshot { revealLabels(snap) }
            }
            .frame(width: world.width, height: world.height)
            .position(x: size.width / 2, y: size.height / 2)
            .frame(width: size.width, height: size.height)
            .clipped()
            if engine.mode.kind == .statueTag && (engine.phase == .telegraph || engine.phase == .live) {
                let c = engine.phase == .telegraph ? Color(red: 0.2, green: 0.9, blue: 0.45) : Color(red: 1, green: 0.23, blue: 0.3)
                Rectangle().strokeBorder(c, lineWidth: 18 * scale)
                    .shadow(color: c, radius: 30 * scale)
                    .allowsHitTesting(false)
            }
            hud
            phaseOverlay
            if engine.isPaused { PausedOverlay(scale: scale) }
            Color.white.opacity(engine.flash).allowsHitTesting(false)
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
    }

    @ViewBuilder private var background: some View {
        if let img = (frozen ? engine.snapshot?.image : nil) ?? engine.liveFrame {
            Image(decorative: img, scale: 1)
                .resizable()
                .aspectRatio(contentMode: .fill)
                .frame(width: world.width, height: world.height)
                .clipped()
                .saturation(engine.phase == .setup || engine.phase == .results ? 0.85 : 1)
                .overlay(Color.black.opacity([Phase.results, .scoreboard, .modeIntro, .menu].contains(engine.phase) ? 0.5 : 0.05))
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

    private var overlayCanvas: some View {
        let engine = self.engine
        return TimelineView(.animation) { _ in
            Canvas { ctx, sz in
                switch engine.phase {
                case .setup:
                    for p in engine.players {
                        guard let pose = p.pose else { continue }
                        let prog = p.isReady ? 1 : engine.holdProgress(.handsUp, player: p.id, hold: 1.0)
                        SceneDrawer.drawRing(pose, color: p.color, progress: prog, in: &ctx, size: sz)
                        SceneDrawer.drawSkeleton(pose, color: p.color, lineWidth: 3, in: &ctx, size: sz)
                    }
                case .telegraph, .live:
                    for p in engine.activePlayers {
                        guard let pose = p.pose else { continue }
                        SceneDrawer.drawSkeleton(pose, color: p.color, lineWidth: 4, in: &ctx, size: sz)
                    }
                case .snapshot, .reveal:
                    if let snap = engine.snapshot {
                        for (id, pose) in snap.poses {
                            SceneDrawer.drawSkeleton(pose, color: PlayerPalette.color(id), lineWidth: 3, in: &ctx, size: sz)
                            if let r = snap.results[id] {
                                SceneDrawer.drawGlows(r.goodPoints, color: .green, radius: 9, in: &ctx, size: sz)
                                SceneDrawer.drawGlows(r.hitPoints, color: .red, radius: 15, in: &ctx, size: sz)
                            }
                        }
                    }
                default:
                    break
                }
            }
        }
        .frame(width: world.width, height: world.height)
        .allowsHitTesting(false)
    }

    private func revealLabels(_ snap: Snapshot) -> some View {
        let rise = CGFloat(min(1, engine.elapsed / 1.2)) * 60 * scale
        return ZStack {
            ForEach(Array(snap.results.keys.sorted()), id: \.self) { id in
                if let r = snap.results[id], let pose = snap.poses[id], let head = pose.head {
                    VStack(spacing: 2 * scale) {
                        Text(r.total > 0 ? "+\(r.total)" : "\(r.total)")
                            .font(Theme.font(70 * scale, .black))
                            .foregroundStyle(r.total >= 0 ? Theme.mint : Theme.coral)
                            .outlined(.white, width: 3 * scale)
                        Text(r.note)
                            .font(Theme.font(22 * scale, .heavy))
                            .foregroundStyle(Theme.navy)
                            .padding(.horizontal, 12 * scale).padding(.vertical, 4 * scale)
                            .background(Capsule().fill(Color.white))
                    }
                    .scaleEffect(0.6 + 0.4 * min(1, engine.elapsed / 0.35))
                    .position(x: head.x * world.width, y: max(60 * scale, head.y * world.height - 90 * scale) - rise)
                }
            }
        }
        .frame(width: world.width, height: world.height)
    }

    // MARK: HUD

    @ViewBuilder private var hud: some View {
        if [Phase.telegraph, .live, .snapshot, .reveal].contains(engine.phase) {
            VStack(spacing: 0) {
                HStack(alignment: .top) {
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
                    Spacer()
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
                .padding(.horizontal, 28 * scale).padding(.top, 16 * scale)

                if !engine.banner.isEmpty {
                    PillBanner(text: engine.banner, size: (engine.phase == .live ? 64 : 38) * scale,
                               fill: engine.phase == .live ? LinearGradient(colors: engine.mode.kind.colors, startPoint: .leading, endPoint: .trailing) : Theme.sky)
                        .scaleEffect(engine.phase == .live ? 1 + 0.05 * CGFloat(sin(engine.elapsed * 9)) : 1)
                        .rotationEffect(.degrees(engine.phase == .live ? -3 : 0))
                        .padding(.top, 10 * scale)
                        .id(engine.banner)
                        .transition(.scale(scale: 0.3).combined(with: .opacity))
                }
                Spacer()
                if engine.phase == .live {
                    let left = engine.phaseDuration - engine.elapsed
                    CountdownBadge(number: max(0, Int(ceil(left))), size: 120 * scale, pulse: left - floor(left))
                        .padding(.bottom, 24 * scale)
                } else if engine.phase == .telegraph {
                    ChunkyBar(value: engine.progress, width: 460 * scale, height: 30 * scale)
                        .padding(.bottom, 36 * scale)
                }
            }
            .animation(Theme.bounce, value: engine.banner)
        }
    }

    // MARK: Phase screens

    @ViewBuilder private var phaseOverlay: some View {
        Group {
            switch engine.phase {
            case .needsCamera:
                MessageCard(scale: scale, title: "Camera access needed",
                            text: "Jom Snap! needs the camera to see players. Turn it on in Settings > Privacy & Security > Camera > Jom Snap!.")
            case .setup:
                SetupOverlay(engine: engine, scale: scale)
            case .menu:
                MenuOverlay(engine: engine, scale: scale, size: size)
            case .modeIntro:
                ModeIntroCard(kind: engine.mode.kind, stage: engine.mode.kind == .boxDodge ? engine.stage : nil,
                              scale: scale, elapsed: engine.elapsed)
            case .scoreboard:
                ScoreboardOverlay(engine: engine, scale: scale, title: "Round \(engine.round + 1) of \(engine.totalRounds)")
            case .results:
                ResultsOverlay(engine: engine, scale: scale)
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
            if let a = player.avatar {
                Image(decorative: a, scale: 1).resizable().scaledToFill()
            } else {
                Text(player.name).font(.system(size: size * 0.36, weight: .black, design: .rounded)).foregroundStyle(.white)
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
                        SceneDrawer.drawSkeleton(pose, color: PlayerPalette.color(id), lineWidth: max(1.5, sz.height / 240), in: &ctx, size: sz)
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
