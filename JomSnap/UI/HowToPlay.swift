import SwiftUI

// The how-to-play screen before each game, in pictures (Kelvin, 2026-12-11: "Make the preparation screen less
// wordy and more on teaching how to play the game with graphics so kids understand too"). Three panels per game:
// what to touch or dodge (with a red "don't touch" or a green "get it" mark), what to do, and what it's worth. A few
// words each, big. The pictures stand on three little stages in the night market.

/// One picture on the how-to-play screen.
struct HowToPanel {
    enum Picture {
        /// One of our 3D models from the asset catalog.
        case art(String)
        /// An SF Symbol in a color.
        case symbol(String, Color)
        /// Funny Faces' cartoon face.
        case face(FaceGoal)
        /// Laser Grid: two emitters with a dotted line that fires now and then.
        case laser
        /// Hole in the Wall: a wall with a body-shaped hole.
        case wall
    }

    enum Mark { case none, avoid, grab }

    var picture: Picture
    var mark: Mark = .none
    var caption: String
    /// What it's worth, like "+2" or "−1"; red when `good` is false.
    var points: String?
    var good = true
}

extension ModeKind {
    /// The three how-to-play pictures for this game, in the art of world `w` (0 to 4) of the stage being played.
    /// `stage` (0 to 9) leaves out things that haven't arrived yet, like bombs before stage 5.
    func howToPanels(stage: Int) -> [HowToPanel] {
        let w = max(0, min(4, stage / 2))
        let green = Theme.green, blue = Color(red: 0.25, green: 0.62, blue: 1), yellow = Theme.sun, pink = Theme.red
        switch self {
        case .boxDodge:
            return [HowToPanel(picture: .art(BoxTheme.allCases[w].sprite(0)), mark: .avoid, caption: "Dodge these!"),
                    HowToPanel(picture: .art("Star"), mark: .grab, caption: "Grab the stars", points: "+2"),
                    HowToPanel(picture: .art("Camera"), caption: "Clear at SNAP!", points: "+6")]
        case .holeInWall:
            return [HowToPanel(picture: .wall, caption: "A wall is coming"),
                    HowToPanel(picture: .art("ActUp"), mark: .grab, caption: "Fit your own hole", points: "+10"),
                    HowToPanel(picture: .art("Camera"), caption: "Hold still at SNAP!")]
        case .statueTag:
            let watcher = StatueWatcher(rawValue: w) ?? .tiger
            // Dancing earns up to 6, the statues up to 4, and every wiggle while one looks costs (2027-01-01).
            return [HowToPanel(picture: .art(watcher.back), caption: "Back turned: DANCE BIG!", points: "Up to 6"),
                    HowToPanel(picture: .art(watcher.front), caption: "Looking: FREEZE!", points: "Up to 4"),
                    HowToPanel(picture: .art("ActDance"), mark: .avoid, caption: "Move while it looks", points: "−1", good: false)]
        case .funnyFaces:
            return [HowToPanel(picture: .face(.bigO), caption: "Copy the face"),
                    HowToPanel(picture: .art("Camera"), caption: "Look at the camera"),
                    HowToPanel(picture: .art("Camera"), caption: "Hold it for SNAP!", points: "+10")]
        case .laserGrid:
            return [HowToPanel(picture: .laser, caption: "Dotted line: a laser!"),
                    HowToPanel(picture: .art("ActStep"), caption: "Get off the lines"),
                    HowToPanel(picture: .art("StormCloud"), mark: .avoid, caption: "They fire on SNAP!", points: "−3", good: false)]
        case .mirrorMe:
            return [HowToPanel(picture: .art("ActHand"), caption: "The leader poses"),
                    HowToPanel(picture: .art("ActPair"), caption: "Everyone copies"),
                    HowToPanel(picture: .art("Camera"), caption: "Closest copy", points: "+10")]
        case .paintSplat:
            let third = stage >= 4
                ? HowToPanel(picture: .art(PaintSplatMode.inkArt), mark: .avoid, caption: "Never the ink!", points: "−2", good: false)
                : HowToPanel(picture: .art("ActHand"), caption: "Pop with your hands")
            return [HowToPanel(picture: .art(PaintSplatMode.ballArt[0]), mark: .grab, caption: "Pop your color", points: "+2"),
                    HowToPanel(picture: .art(PaintSplatMode.ballArt[1]), mark: .avoid, caption: "Not the other color", points: "−1", good: false),
                    third]
        case .hotPotato:
            return [HowToPanel(picture: .art(HotItem.allCases[w].sprite), caption: "It hops onto heads"),
                    HowToPanel(picture: .art("ActStep"), caption: "Step out from under it", points: "+3"),
                    HowToPanel(picture: .art("Bomb"), mark: .avoid, caption: "Safe at the BOOM", points: "+7")]
        case .rubberBand:
            return [HowToPanel(picture: .symbol("arrow.up.circle.fill", green), caption: "Low band: JUMP!", points: "+8"),
                    HowToPanel(picture: .symbol("arrow.down.circle.fill", blue), caption: "High band: DUCK!", points: "+8"),
                    HowToPanel(picture: .art("Camera"), caption: "Lots of room", points: "+2")]
        case .teamShape:
            return [HowToPanel(picture: .art(TeamShapeMode.tokens[w]), mark: .grab, caption: "Cover the shape"),
                    HowToPanel(picture: .art("ActTeam"), caption: "As a team", points: "+6"),
                    HowToPanel(picture: .art("ActHand"), caption: "Your own coins", points: "+4")]
        case .rhythmDodge:
            return [HowToPanel(picture: .art(RhythmDodgeMode.crates[w]), mark: .avoid, caption: "Crates drop on the beat"),
                    HowToPanel(picture: .symbol("music.note", pink), caption: "Dodge each one", points: "+1"),
                    HowToPanel(picture: .symbol("flame.fill", yellow), caption: "No misses", points: "+2")]
        case .bossBattle:
            return [HowToPanel(picture: .art("Target"), mark: .grab, caption: "Punch the targets", points: "+2"),
                    HowToPanel(picture: .art("StormCloud"), mark: .avoid, caption: "Leave the storm zones", points: "+4"),
                    HowToPanel(picture: .art(BossLook.allCases[w].sprite), caption: "Ohhhhh SNAP!")]
        case .superSave:
            let ball = SaveBall.world(w).sprite
            return stage >= 4
                ? [HowToPanel(picture: .art(ball), mark: .grab, caption: "Block it with a hand", points: "+2"),
                   HowToPanel(picture: .symbol("scope", blue), caption: "Your ring: your ball"),
                   HowToPanel(picture: .art("Bomb"), mark: .avoid, caption: "Don't touch bombs!", points: "−2", good: false)]
                : [HowToPanel(picture: .art(ball), mark: .grab, caption: "Block it with a hand", points: "+2"),
                   HowToPanel(picture: .symbol("scope", blue), caption: "Your ring: your ball"),
                   HowToPanel(picture: .art("ActHand"), caption: "Hands up!")]
        case .popUpPals:
            let pal = PalLook.world(w).first?.sprite ?? "PalTiger"
            let third = stage >= 3
                ? HowToPanel(picture: .art(PalLook.spiky), mark: .avoid, caption: "Leave the spikes!", points: "−2", good: false)
                : HowToPanel(picture: .art("ActHand"), caption: "Be quick!")
            return [HowToPanel(picture: .art(pal), mark: .grab, caption: "Bop the pals", points: "+1"),
                    HowToPanel(picture: .art(PalLook.gold), mark: .grab, caption: "Gold coin", points: "+3"),
                    third]
        case .tugOfWar:
            let third = stage >= 2
                ? HowToPanel(picture: .symbol("arrow.down.circle.fill", green), caption: "DOWN! Crouch low")
                : HowToPanel(picture: .art("ActTeam"), caption: "Pull together!", points: "+2")
            return [HowToPanel(picture: .symbol("circle.circle.fill", blue), caption: "Wait for the ring"),
                    HowToPanel(picture: .art("PullTiger"), caption: "Pull to your side!", points: "+6"),
                    third]
        }
    }
}

/// The how-to-play screen: three pictures in a row, and a ring that counts down to the start. It starts by itself
/// (no raised hands: Kelvin, 2026-12-11).
struct ModeIntroCard: View {
    @ObservedObject var engine: GameEngine
    let scale: CGFloat
    let size: CGSize
    @Environment(\.portraitLayout) private var portrait
    @Environment(\.topCutout) private var cutout
    @Environment(\.sideCutout) private var side

    private var kind: ModeKind { engine.mode.kind }
    private var stageIndex: Int { engine.stage.kind == kind ? engine.stage.index : 0 }

    var body: some View {
        let panels = Array(kind.howToPanels(stage: stageIndex).enumerated())
        ZStack {
            Backdrop(name: portrait ? "WorldTall" : WorldArt.howTo, size: size)
            if portrait {
                VStack(spacing: 26 * scale) {
                    ForEach(panels, id: \.offset) { k, p in
                        HStack(spacing: 20 * scale) {
                            HowToPicture(panel: p, side: 230 * scale, time: engine.clock + Double(k))
                            HowToCaption(panel: p, scale: scale, wide: 380 * scale)
                        }
                        .opacity(shown(k) ? 1 : 0)
                        .animation(Theme.bounce, value: shown(k))
                    }
                }
            } else {
                // The three little stages of the picture, at 462, 960 and 1458 of its 1920.
                let unit = max(size.width / 1920, size.height / 1080)
                ForEach(panels, id: \.offset) { k, p in
                    let x = size.width / 2 + CGFloat(k - 1) * 498 * unit
                    // One after another, so eyes follow them in order.
                    Group {
                        HowToPicture(panel: p, side: 400 * unit, time: engine.clock + Double(k))
                            .position(x: x, y: size.height / 2 + 5 * unit)
                        HowToCaption(panel: p, scale: scale, wide: 315 * scale)
                            .position(x: x, y: min(size.height / 2 + 325 * unit, size.height - 74 * scale))
                    }
                    .scaleEffect(shown(k) ? 1 : 0.8)
                    .opacity(shown(k) ? 1 : 0)
                    .animation(Theme.bounce, value: shown(k))
                }
            }
            VStack(spacing: 10 * scale) {
                PillBanner(text: kind.title, size: 54 * scale)
                if let line { HintPill(text: line, scale: scale) }
                Spacer(minLength: 0)
                if portrait { countdown }
            }
            .padding(.top, portrait ? max(80 * scale, cutout + 10) : 24 * scale)
            .padding(.bottom, 40 * scale)
            // Lying down, the words need the bottom of the screen.
            if !portrait {
                countdown
                    .padding(.leading, max(30 * scale, side + 8))
                    .padding(.top, 24 * scale)
                    .frame(width: size.width, height: size.height, alignment: .topLeading)
            }
        }
        .frame(width: size.width, height: size.height)
    }

    private func shown(_ k: Int) -> Bool { engine.elapsed > 0.2 + 0.45 * Double(k) }

    private var line: String? {
        if engine.isParty { return "Game \(engine.partyIndex + 1) of \(engine.partyQueue.count)" }
        return engine.stage.kind == kind ? "Stage \(engine.stage.number): \(engine.stage.twist)" : nil
    }

    private var countdown: some View {
        let left = max(0, engine.phaseDuration - engine.elapsed)
        return HStack(spacing: 14 * scale) {
            ZStack {
                HoldRing(progress: engine.phaseDuration > 0 ? left / engine.phaseDuration : 0, color: Theme.red, width: 8 * scale)
                Text("\(Int(ceil(left)))").font(Theme.font(30 * scale, .black))
            }
            .frame(width: 60 * scale, height: 60 * scale)
            Text("Get ready").font(Theme.font(30 * scale, .black))
        }
        .foregroundStyle(Theme.ink)
        .padding(.leading, 8 * scale).padding(.trailing, 30 * scale)
        .frame(height: 74 * scale)
        .panel(radius: 37 * scale, depth: 7 * scale)
    }
}

/// The words under a how-to-play picture, and what it's worth.
struct HowToCaption: View {
    let panel: HowToPanel
    let scale: CGFloat
    let wide: CGFloat

    var body: some View {
        VStack(spacing: 2 * scale) {
            Text(panel.caption)
                .font(Theme.font(28 * scale, .black)).foregroundStyle(Theme.ink)
                .multilineTextAlignment(.center)
                .lineLimit(2).minimumScaleFactor(0.7)
                .fixedSize(horizontal: false, vertical: true)
            if let pts = panel.points {
                // "−1 point", but "+2 points" and "Up to 6 points".
                Text(pts + (pts.hasSuffix("1") && !pts.hasSuffix("11") && !pts.hasSuffix("01") ? " point" : " points"))
                    .font(Theme.font(23 * scale, .black))
                    .foregroundStyle(panel.good ? ScoreboardOverlay.plus : ScoreboardOverlay.minus)
            }
        }
        .padding(.horizontal, 22 * scale)
        .padding(.vertical, 11 * scale)
        .frame(minWidth: 210 * scale, maxWidth: wide)
        .fixedSize(horizontal: false, vertical: true)
        .panel(radius: 30 * scale, depth: 7 * scale)
    }
}

/// One how-to-play picture with its "don't touch" or "get it" mark.
struct HowToPicture: View {
    let panel: HowToPanel
    let side: CGFloat
    let time: Double

    var body: some View {
        let s = side
        ZStack {
            switch panel.mark {
            case .avoid: AvoidMark(time: time, badge: false).padding(s * 0.04)
            case .grab: GrabMark().padding(s * 0.04)
            case .none: EmptyView()
            }
            content(s)
            switch panel.mark {
            case .avoid: NoTouchBadge(size: s * 0.24).frame(width: s, height: s, alignment: .topTrailing)
            case .grab: FoundTick(size: s * 0.2).frame(width: s, height: s, alignment: .topTrailing)
            case .none: EmptyView()
            }
        }
        .frame(width: s, height: s)
    }

    @ViewBuilder private func content(_ s: CGFloat) -> some View {
        let bob = CGFloat(sin(time * 3)) * s * 0.015
        switch panel.picture {
        case let .art(name):
            Image(name)
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .padding(panel.mark == .none ? 0 : s * 0.14)
                .offset(y: bob)
        case let .symbol(name, color):
            Image(systemName: name)
                .font(.system(size: s * 0.34, weight: .black))
                .foregroundStyle(color)
                .frame(width: s * 0.68, height: s * 0.68)
                .background(Circle().fill(Color.white))
                .offset(y: bob)
        case let .face(goal):
            PromptFace(goal: goal, time: time)
                .padding(s * 0.12)
        case .laser:
            LaserDemo(time: time)
                .padding(s * 0.12)
        case .wall:
            WallDemo()
                .padding(s * 0.1)
        }
    }
}

/// "Get it!": a solid green ring on white, the friendly opposite of AvoidMark.
struct GrabMark: View {
    var body: some View {
        GeometryReader { g in
            let s = min(g.size.width, g.size.height)
            ZStack {
                Circle().fill(Color.white.opacity(0.9))
                Circle().strokeBorder(Theme.green, lineWidth: max(3, s * 0.05))
            }
            .frame(width: g.size.width, height: g.size.height)
        }
        .allowsHitTesting(false)
    }
}

/// Laser Grid in small: two emitters and the dotted line between them, which fires for a moment every couple of
/// seconds, like on SNAP!.
struct LaserDemo: View {
    let time: Double

    var body: some View {
        Canvas { ctx, sz in
            let a = CGPoint(x: sz.width * 0.12, y: sz.height * 0.78), b = CGPoint(x: sz.width * 0.88, y: sz.height * 0.22)
            let firing = time.truncatingRemainder(dividingBy: 2.2) > 1.6
            var line = Path()
            line.move(to: a)
            line.addLine(to: b)
            let pink = Color(red: 1, green: 0.25, blue: 0.6)
            if firing {
                ctx.stroke(line, with: .color(pink.opacity(0.4)), style: StrokeStyle(lineWidth: sz.height * 0.1, lineCap: .round))
                ctx.stroke(line, with: .color(pink), style: StrokeStyle(lineWidth: sz.height * 0.045, lineCap: .round))
                ctx.stroke(line, with: .color(.white), style: StrokeStyle(lineWidth: sz.height * 0.016, lineCap: .round))
            } else {
                ctx.stroke(line, with: .color(pink), style: StrokeStyle(lineWidth: sz.height * 0.025, lineCap: .round,
                                                                         dash: [sz.height * 0.035, sz.height * 0.05],
                                                                         dashPhase: CGFloat(-time * 40)))
            }
            for p in [a, b] {
                let r = sz.height * 0.09
                ctx.fill(Path(ellipseIn: CGRect(x: p.x - r * 1.6, y: p.y - r * 1.6, width: r * 3.2, height: r * 3.2)),
                         with: .radialGradient(Gradient(colors: [pink.opacity(0.5), .clear]), center: p, startRadius: 0, endRadius: r * 1.6))
                ctx.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: 2 * r, height: 2 * r)), with: .color(Theme.ink))
                ctx.fill(Path(ellipseIn: CGRect(x: p.x - r * 0.5, y: p.y - r * 0.5, width: r, height: r)), with: .color(.white))
            }
        }
    }
}

/// Hole in the Wall in small: a brick-red wall with a body-shaped hole.
struct WallDemo: View {
    var body: some View {
        GeometryReader { g in
            let s = min(g.size.width, g.size.height)
            ZStack {
                RoundedRectangle(cornerRadius: s * 0.12)
                    .fill(LinearGradient(colors: WallLook.brick.colors, startPoint: .top, endPoint: .bottom))
                    .overlay(RoundedRectangle(cornerRadius: s * 0.12).stroke(Color.white, lineWidth: max(2, s * 0.03)))
                Image(systemName: "figure.arms.open")
                    .font(.system(size: s * 0.62, weight: .black))
                    .foregroundStyle(Theme.ink.opacity(0.75))
            }
            .frame(width: s, height: s)
            .frame(width: g.size.width, height: g.size.height)
        }
    }
}
