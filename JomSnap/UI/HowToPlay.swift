import SwiftUI

// The how-to-play screen before each game, in pictures (Kelvin, 2026-12-11: "Make the preparation screen less
// wordy and more on teaching how to play the game with graphics so kids understand too"). Three panels per game:
// what to touch or dodge (the game's own Kenney art, with a red "don't touch" or a green "get it" mark), what to
// do, and what it's worth. A few words each, big.

/// One picture on the how-to-play screen.
struct HowToPanel {
    enum Picture {
        /// A rendered Kenney model from the asset catalog.
        case art(String)
        /// An SF Symbol in a color.
        case symbol(String, Color)
        /// Funny Faces' cartoon face.
        case face(FaceGoal)
        /// Laser Grid: two emitters with a dotted line that fires now and then.
        case laser
        /// Hole in the Wall: a wall with a body-shaped hole.
        case wall
        /// "Jooom... SNAP!" in small.
        case jom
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
        let green = Theme.mint, blue = Color(red: 0.25, green: 0.62, blue: 1), yellow = Theme.sun, pink = Theme.coral
        switch self {
        case .boxDodge:
            return [HowToPanel(picture: .art(BoxTheme.allCases[w].sprite(0)), mark: .avoid, caption: "Dodge them!"),
                    HowToPanel(picture: .art("ItemStar"), mark: .grab, caption: "Grab the stars", points: "+2"),
                    HowToPanel(picture: .jom, caption: "Clear at SNAP!", points: "+6")]
        case .holeInWall:
            return [HowToPanel(picture: .wall, caption: "A wall is coming"),
                    HowToPanel(picture: .symbol("figure.arms.open", green), mark: .grab, caption: "Fit your own hole", points: "+10"),
                    HowToPanel(picture: .jom, caption: "Hold still at SNAP!")]
        case .statueTag:
            let watcher = StatueWatcher(rawValue: w) ?? .kid
            return [HowToPanel(picture: .art(watcher.back), caption: "Back turned: DANCE!", points: "+1 +2 +3"),
                    HowToPanel(picture: .art(watcher.front), mark: .avoid, caption: "Looking: FREEZE!", points: "−1", good: false),
                    HowToPanel(picture: .symbol("figure.jumprope", blue), caption: "Jump, arms up!", points: "+3")]
        case .funnyFaces:
            return [HowToPanel(picture: .face(.bigO), caption: "Copy the face"),
                    HowToPanel(picture: .symbol("camera.fill", blue), caption: "Look at the camera"),
                    HowToPanel(picture: .jom, caption: "Hold it for SNAP!", points: "+10")]
        case .laserGrid:
            return [HowToPanel(picture: .laser, caption: "Dotted line: a laser!"),
                    HowToPanel(picture: .symbol("figure.cooldown", green), caption: "Get off the lines"),
                    HowToPanel(picture: .symbol("bolt.fill", yellow), mark: .avoid, caption: "They fire on SNAP!", points: "−3", good: false)]
        case .mirrorMe:
            return [HowToPanel(picture: .symbol("figure.arms.open", pink), caption: "The leader poses"),
                    HowToPanel(picture: .symbol("figure.2.arms.open", blue), caption: "Everyone copies"),
                    HowToPanel(picture: .jom, caption: "Closest copy", points: "+10")]
        case .paintSplat:
            let third = stage >= 4
                ? HowToPanel(picture: .art(PaintSplatMode.inkArt), mark: .avoid, caption: "Never the ink!", points: "−2", good: false)
                : HowToPanel(picture: .symbol("hand.raised.fill", green), caption: "Pop with your hands")
            return [HowToPanel(picture: .art(PaintSplatMode.ballArt[0]), mark: .grab, caption: "Pop your color", points: "+2"),
                    HowToPanel(picture: .art(PaintSplatMode.ballArt[1]), mark: .avoid, caption: "Not the other color", points: "−1", good: false),
                    third]
        case .hotPotato:
            return [HowToPanel(picture: .art(HotItem.allCases[w].sprite), caption: "It hops onto heads"),
                    HowToPanel(picture: .symbol("figure.run", green), caption: "Step out from under it", points: "+3"),
                    HowToPanel(picture: .symbol("burst.fill", pink), mark: .avoid, caption: "Safe at the BOOM", points: "+7")]
        case .rubberBand:
            return [HowToPanel(picture: .symbol("arrow.up.circle.fill", green), caption: "Low band: JUMP!", points: "+8"),
                    HowToPanel(picture: .symbol("arrow.down.circle.fill", blue), caption: "High band: DUCK!", points: "+8"),
                    HowToPanel(picture: .jom, caption: "Lots of room", points: "+2")]
        case .teamShape:
            return [HowToPanel(picture: .art(TeamShapeMode.tokens[w]), mark: .grab, caption: "Cover the shape"),
                    HowToPanel(picture: .symbol("person.3.fill", blue), caption: "As a team", points: "+6"),
                    HowToPanel(picture: .symbol("hand.raised.fill", green), caption: "Your own coins", points: "+4")]
        case .rhythmDodge:
            return [HowToPanel(picture: .art(RhythmDodgeMode.crates[w]), mark: .avoid, caption: "Crates drop on the beat"),
                    HowToPanel(picture: .symbol("music.note", pink), caption: "Dodge each one", points: "+1"),
                    HowToPanel(picture: .symbol("flame.fill", yellow), caption: "No misses", points: "+2")]
        case .bossBattle:
            return [HowToPanel(picture: .art("ItemTarget"), mark: .grab, caption: "Punch the targets", points: "+2"),
                    HowToPanel(picture: .symbol("cloud.bolt.fill", yellow), mark: .avoid, caption: "Leave the storm zones", points: "+4"),
                    HowToPanel(picture: .art(BossLook.allCases[w].sprite), caption: "Ohhhhh SNAP!")]
        case .superSave:
            let ball = SaveBall.world(w).sprite
            return stage >= 4
                ? [HowToPanel(picture: .art(ball), mark: .grab, caption: "Block it with a hand", points: "+2"),
                   HowToPanel(picture: .symbol("scope", blue), caption: "Your ring: your ball"),
                   HowToPanel(picture: .art("ItemBomb"), mark: .avoid, caption: "Don't touch bombs!", points: "−2", good: false)]
                : [HowToPanel(picture: .art(ball), mark: .grab, caption: "Block it with a hand", points: "+2"),
                   HowToPanel(picture: .symbol("scope", blue), caption: "Your ring: your ball"),
                   HowToPanel(picture: .symbol("hand.raised.fill", green), caption: "Hands up!")]
        case .popUpPals:
            let pal = PalLook.world(w).first?.sprite ?? "PetBunny"
            let third = stage >= 3
                ? HowToPanel(picture: .art(PalLook.spiky), mark: .avoid, caption: "Leave the spikes!", points: "−2", good: false)
                : HowToPanel(picture: .symbol("hand.raised.fill", green), caption: "Be quick!")
            return [HowToPanel(picture: .art(pal), mark: .grab, caption: "Bop the pals", points: "+1"),
                    HowToPanel(picture: .art(PalLook.gold), mark: .grab, caption: "Gold coin", points: "+3"),
                    third]
        case .tugOfWar:
            let third = stage >= 2
                ? HowToPanel(picture: .symbol("arrow.down.circle.fill", green), caption: "DOWN! Crouch low")
                : HowToPanel(picture: .symbol("person.2.fill", green), caption: "Pull together!", points: "+2")
            return [HowToPanel(picture: .symbol("circle.circle.fill", blue), caption: "Wait for the ring"),
                    HowToPanel(picture: .symbol("arrow.left.and.right.circle.fill", blue), caption: "Pull to your side!", points: "+6"),
                    third]
        }
    }
}

/// The how-to-play screen: the game and stage, three picture panels, and who's playing with "Starting in…".
/// It starts by itself (no raised hands: Kelvin, 2026-12-11).
struct ModeIntroCard: View {
    @ObservedObject var engine: GameEngine
    let scale: CGFloat
    let size: CGSize
    @Environment(\.portraitLayout) private var portrait

    private var kind: ModeKind { engine.mode.kind }
    private var stageIndex: Int { engine.stage.kind == kind ? engine.stage.index : 0 }

    var body: some View {
        ZStack {
            LinearGradient(colors: kind.colors.map { $0.opacity(0.92) }, startPoint: .topLeading, endPoint: .bottomTrailing)
            SunburstView().opacity(0.6)
            VStack(spacing: (portrait ? 30 : 20) * scale) {
                header
                panels
                footer
            }
            .padding(.horizontal, 30 * scale)
        }
    }

    private var header: some View {
        HStack(spacing: 16 * scale) {
            Image(kind.art)
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .padding(10 * scale)
                .frame(width: 92 * scale, height: 92 * scale)
                .background(Circle().fill(LinearGradient(colors: kind.colors, startPoint: .top, endPoint: .bottom))
                    .overlay(Circle().stroke(Color.white, lineWidth: 6 * scale)))
                .rotationEffect(.degrees(sin(engine.elapsed * 4) * 6))
            VStack(alignment: .leading, spacing: 2 * scale) {
                if engine.isParty {
                    Text("PARTY · GAME \(engine.partyIndex + 1) OF \(engine.partyQueue.count)")
                        .font(Theme.font(17 * scale, .black)).foregroundStyle(Theme.coral)
                }
                Text(kind.title).font(Theme.font(44 * scale, .black)).foregroundStyle(Theme.navy)
                    .lineLimit(1).minimumScaleFactor(0.6)
                if engine.stage.kind == kind {
                    Text("Stage \(engine.stage.number): \(engine.stage.twist)")
                        .font(Theme.font(21 * scale, .black)).foregroundStyle(Theme.coral)
                        .lineLimit(1).minimumScaleFactor(0.7)
                }
            }
            Snappy(size: 84 * scale, mood: .excited, time: engine.clock)
        }
        .padding(.leading, 14 * scale).padding(.trailing, 22 * scale).padding(.vertical, 10 * scale)
        .partyCard(radius: 30 * scale, scale: scale)
    }

    /// Panel width: three across, on any screen.
    private var side: CGFloat {
        let room = size.width - 60 * scale - 2 * 18 * scale
        return min((portrait ? 230 : 280) * scale, room / 3)
    }

    private var panels: some View {
        HStack(alignment: .top, spacing: 18 * scale) {
            ForEach(Array(kind.howToPanels(stage: stageIndex).enumerated()), id: \.offset) { k, p in
                // One after another, so eyes follow them in order.
                let shown = engine.elapsed > 0.2 + 0.45 * Double(k)
                HowToPanelView(panel: p, number: k + 1, kind: kind, side: side, scale: scale, time: engine.clock)
                    .scaleEffect(shown ? 1 : 0.6)
                    .opacity(shown ? 1 : 0)
                    .animation(Theme.bounce, value: shown)
            }
        }
    }

    private var footer: some View {
        let left = max(0, Int(ceil(engine.phaseDuration - engine.elapsed)))
        return VStack(spacing: 10 * scale) {
            HStack(spacing: 10 * scale) {
                ForEach(engine.activePlayers) { p in
                    VStack(spacing: 3 * scale) {
                        AvatarView(player: p, size: 58 * scale)
                        Text(p.name).font(Theme.font(16 * scale, .black)).foregroundStyle(Theme.navy)
                            .lineLimit(1).minimumScaleFactor(0.6)
                    }
                    .padding(8 * scale)
                    .frame(width: 104 * scale)
                    .partyCard(p.color, radius: 20 * scale, scale: scale * 0.7)
                }
                PillBanner(text: "Starting in \(left)…", size: 30 * scale, fill: Theme.sky)
                    .padding(.leading, 8 * scale)
            }
            HStack(spacing: 8 * scale) {
                Image(systemName: "pause.circle.fill").font(.system(size: 20 * scale, weight: .bold))
                Text("P1: cross your arms for 2 seconds to pause")
                    .font(Theme.font(17 * scale, .heavy))
            }
            .foregroundStyle(.white)
            .outlined(Theme.navy.opacity(0.45), width: 1.5 * scale)
        }
    }
}

/// One how-to-play picture: the picture with its mark, a few big words, and what it's worth.
struct HowToPanelView: View {
    let panel: HowToPanel
    let number: Int
    let kind: ModeKind
    let side: CGFloat
    let scale: CGFloat
    let time: Double

    var body: some View {
        VStack(spacing: 8 * scale) {
            picture
                .frame(width: side * 0.66, height: side * 0.66)
            Text(panel.caption)
                .font(Theme.font(min(30 * scale, side * 0.105), .black))
                .foregroundStyle(Theme.navy)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.7)
                .fixedSize(horizontal: false, vertical: true)
            if let pts = panel.points { pointsChip(pts) }
            Spacer(minLength: 0)
        }
        .padding(.top, 14 * scale).padding(.horizontal, 12 * scale).padding(.bottom, 12 * scale)
        .frame(width: side, height: side * 1.3)
        .partyCard(radius: 30 * scale, scale: scale)
        .overlay(alignment: .topLeading) {
            Text("\(number)")
                .font(Theme.font(22 * scale, .black)).foregroundStyle(.white)
                .frame(width: 40 * scale, height: 40 * scale)
                .background(Circle().fill(kind.colors.first ?? Theme.coral))
                .overlay(Circle().stroke(Color.white, lineWidth: 3 * scale))
                .offset(x: -10 * scale, y: -10 * scale)
        }
    }

    private var picture: some View {
        let s = side * 0.66
        return ZStack {
            Circle().fill((kind.colors.first ?? Theme.sun).opacity(0.16))
            switch panel.mark {
            case .avoid: AvoidMark(time: time, badge: false)
            case .grab: GrabMark(time: time)
            case .none: EmptyView()
            }
            content(s)
            switch panel.mark {
            case .avoid: NoTouchBadge(size: s * 0.3).frame(width: s, height: s, alignment: .topTrailing)
            case .grab: GrabBadge(size: s * 0.3).frame(width: s, height: s, alignment: .topTrailing)
            case .none: EmptyView()
            }
        }
    }

    @ViewBuilder private func content(_ s: CGFloat) -> some View {
        let bob = CGFloat(sin(time * 3 + Double(number))) * s * 0.03
        switch panel.picture {
        case let .art(name):
            Image(name)
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .padding(s * 0.14)
                .offset(y: bob)
        case let .symbol(name, color):
            Image(systemName: name)
                .font(.system(size: s * 0.46, weight: .black))
                .foregroundStyle(color)
                .shadow(color: Theme.navy.opacity(0.35), radius: 0, x: 0, y: 4 * scale)
                .offset(y: bob)
        case let .face(goal):
            PromptFace(goal: goal, time: time)
                .padding(s * 0.14)
        case .laser:
            LaserDemo(time: time)
                .padding(s * 0.08)
        case .wall:
            WallDemo(scale: scale)
                .padding(s * 0.1)
        case .jom:
            JomDemo(size: s, time: time)
        }
    }

    private func pointsChip(_ text: String) -> some View {
        Text(text)
            .font(Theme.font(24 * scale, .black))
            .foregroundStyle(.white)
            .padding(.horizontal, 14 * scale).padding(.vertical, 3 * scale)
            .background(Capsule().fill(panel.good ? Theme.mint : AvoidMark.red))
            .overlay(Capsule().stroke(Color.white, lineWidth: 3 * scale))
            .fixedSize()
    }
}

/// "Get it!": a green glow and a turning dashed green ring, the opposite of AvoidMark.
struct GrabMark: View {
    let time: Double

    var body: some View {
        GeometryReader { g in
            let s = min(g.size.width, g.size.height)
            ZStack {
                Circle()
                    .fill(RadialGradient(colors: [Theme.mint.opacity(0.45), Theme.mint.opacity(0.18), .clear],
                                         center: .center, startRadius: s * 0.08, endRadius: s * 0.55))
                Circle()
                    .stroke(Theme.mint, style: StrokeStyle(lineWidth: max(3, s * 0.05), lineCap: .round, dash: [s * 0.15, s * 0.09]))
                    .rotationEffect(.degrees(-time * 70))
                    .padding(s * 0.04)
            }
            .frame(width: g.size.width, height: g.size.height)
        }
        .allowsHitTesting(false)
    }
}

/// A green badge with a tick: "get this one".
struct GrabBadge: View {
    let size: CGFloat

    var body: some View {
        Image(systemName: "checkmark")
            .font(.system(size: size * 0.5, weight: .black))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(Circle().fill(Theme.mint))
            .overlay(Circle().stroke(Color.white, lineWidth: max(2, size * 0.09)))
            .shadow(color: Theme.navy.opacity(0.35), radius: 0, x: 0, y: size * 0.06)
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
                ctx.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: 2 * r, height: 2 * r)), with: .color(Theme.navy))
                ctx.fill(Path(ellipseIn: CGRect(x: p.x - r * 0.5, y: p.y - r * 0.5, width: r, height: r)), with: .color(.white))
            }
        }
    }
}

/// Hole in the Wall in small: a brick-red wall with a body-shaped hole.
struct WallDemo: View {
    let scale: CGFloat

    var body: some View {
        GeometryReader { g in
            let s = min(g.size.width, g.size.height)
            ZStack {
                RoundedRectangle(cornerRadius: s * 0.12)
                    .fill(LinearGradient(colors: WallLook.brick.colors, startPoint: .top, endPoint: .bottom))
                    .overlay(RoundedRectangle(cornerRadius: s * 0.12).stroke(Color.white, lineWidth: 4 * scale))
                Image(systemName: "figure.arms.open")
                    .font(.system(size: s * 0.62, weight: .black))
                    .foregroundStyle(Theme.navy.opacity(0.75))
            }
            .frame(width: s, height: s)
            .frame(width: g.size.width, height: g.size.height)
        }
    }
}

/// "Jooom... SNAP!" in small: the o's grow one by one, then SNAP! pops, over and over.
struct JomDemo: View {
    let size: CGFloat
    let time: Double

    var body: some View {
        let cycle = time.truncatingRemainder(dividingBy: 2.4)
        let os = min(4, Int(cycle / 0.35) + 1)
        let snap = cycle > 1.6
        let f = size * 0.2
        return VStack(spacing: size * 0.02) {
            HStack(spacing: 0) {
                Text("J").foregroundStyle(.white)
                ForEach(0..<os, id: \.self) { _ in Text("o").foregroundStyle(Theme.sun) }
                Text("m").foregroundStyle(.white)
            }
            .font(Theme.font(f, .black))
            .outlined(Theme.navy, width: max(1.5, f * 0.06))
            .fixedSize()
            Text("SNAP!")
                .font(Theme.font(f * 1.2, .black))
                .foregroundStyle(.white)
                .outlined(Theme.navy, width: max(1.5, f * 0.06))
                .padding(.horizontal, f * 0.4).padding(.vertical, f * 0.1)
                .background(Capsule().fill(Theme.party))
                .scaleEffect(snap ? 1 : 0.6)
                .opacity(snap ? 1 : 0.25)
                .fixedSize()
        }
    }
}
