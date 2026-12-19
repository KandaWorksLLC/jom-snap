import SwiftUI

// MARK: - Shapes

// MARK: - Cards and screens

struct MessageCard: View {
    let scale: CGFloat
    let title: String
    let text: String

    var body: some View {
        VStack(spacing: 16 * scale) {
            Text(title).font(Theme.font(44 * scale, .black))
            Text(text).font(Theme.font(24 * scale, .semibold)).multilineTextAlignment(.center)
        }
        .foregroundStyle(Theme.navy)
        .padding(40 * scale)
        .partyCard(radius: 30 * scale, scale: scale)
        .frame(maxWidth: 1000 * scale)
    }
}

struct PausedOverlay: View {
    var by: String?
    let scale: CGFloat

    var body: some View {
        ZStack {
            Theme.sky.opacity(0.85)
            VStack(spacing: 18 * scale) {
                Image(systemName: "pause.fill")
                    .font(.system(size: 70 * scale, weight: .black))
                    .foregroundStyle(.white)
                    .frame(width: 150 * scale, height: 150 * scale)
                    .background(Circle().fill(Theme.coral).overlay(Circle().stroke(Color.white, lineWidth: 8 * scale)))
                PillBanner(text: "Paused", size: 60 * scale)
                if let by {
                    Text("Paused by \(by)")
                        .font(Theme.font(30 * scale, .black)).foregroundStyle(Theme.navy)
                        .padding(.horizontal, 20 * scale).padding(.vertical, 8 * scale)
                        .background(Capsule().fill(Color.white))
                }
                Text("Raise both hands to carry on")
                    .font(Theme.font(28 * scale, .heavy)).foregroundStyle(.white).outlined(Theme.navy.opacity(0.5))
            }
        }
    }
}

/// Shows while the main player holds the pause sign, so nobody is surprised when the game stops,
/// and the person doing it by accident sees it in time to drop their arms.
struct PausingMeter: View {
    @ObservedObject var engine: GameEngine
    let scale: CGFloat

    var body: some View {
        let prog = engine.pauseProgress
        if prog > 0.05, let host = engine.mainPlayer {
            VStack {
                HStack(spacing: 12 * scale) {
                    ZStack {
                        Circle().stroke(Color.white.opacity(0.35), lineWidth: 7 * scale)
                        Circle().trim(from: 0, to: prog)
                            .stroke(Theme.coral, style: StrokeStyle(lineWidth: 7 * scale, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                        Image(systemName: "pause.fill")
                            .font(.system(size: 20 * scale, weight: .black)).foregroundStyle(.white)
                    }
                    .frame(width: 48 * scale, height: 48 * scale)
                    VStack(alignment: .leading, spacing: 0) {
                        Text("Pausing...")
                            .font(Theme.font(26 * scale, .black)).foregroundStyle(.white)
                        Text("\(host.name) is crossing arms. Drop them to keep playing.")
                            .font(Theme.font(16 * scale, .heavy)).foregroundStyle(.white.opacity(0.9))
                    }
                }
                .padding(.horizontal, 22 * scale).padding(.vertical, 12 * scale)
                .background(Capsule().fill(Theme.navy.opacity(0.85)).overlay(Capsule().stroke(Theme.coral, lineWidth: 4 * scale)))
                .padding(.top, 110 * scale)
                Spacer()
            }
            .allowsHitTesting(false)
            .transition(.opacity)
        }
    }
}

/// One of a game's 10 stages on the stage picker: its world's art, name and stars.
struct StageTile: View {
    let stage: GameStage
    let earned: Int
    let scale: CGFloat
    let hovered: Bool
    let progress: Double
    let time: Double

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 26 * scale)
        VStack(spacing: 4 * scale) {
            Text("Stage \(stage.number)")
                .font(Theme.font(16 * scale, .black)).foregroundStyle(Theme.navy)
                .padding(.horizontal, 12 * scale).padding(.vertical, 2 * scale)
                .background(Capsule().fill(Color.white))
                .padding(.top, 8 * scale)
            // The world's picture: a rendered Kenney model (CC0), as big as the tile leaves room for.
            Image(stage.art)
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(.horizontal, 10 * scale)
                .shadow(color: Theme.navy.opacity(0.35), radius: 0, x: 0, y: 3 * scale)
                .offset(y: hovered ? CGFloat(sin(time * 4)) * 4 * scale : 0)
            Text(stage.title)
                .font(Theme.font(19 * scale, .black)).foregroundStyle(.white)
                .outlined(Theme.navy.opacity(0.6), width: 1.5 * scale)
                .lineLimit(1).minimumScaleFactor(0.7)
                .padding(.horizontal, 6 * scale)
            HStack(spacing: 2 * scale) {
                ForEach(0..<3, id: \.self) { k in
                    Image(systemName: "star.fill")
                        .foregroundStyle(k < earned ? Theme.sun : Color.white.opacity(0.4))
                }
            }
            .font(.system(size: 16 * scale, weight: .black))
            .padding(.bottom, 8 * scale)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        // See-through over the live camera, like the game tiles.
        .background(shape.fill(LinearGradient(colors: stage.colors.map { $0.opacity(hovered ? 0.6 : 0.4) }, startPoint: .top, endPoint: .bottom)))
        .overlay(shape.stroke(Color.white, lineWidth: 5 * scale))
        .overlay(shape.trim(from: 0, to: progress).stroke(Theme.sun, style: StrokeStyle(lineWidth: 10 * scale, lineCap: .round)))
        .shadow(color: Theme.navy.opacity(0.45), radius: 0, x: 0, y: 6 * scale)
        // Idle tiles sit slightly smaller; the hovered one is shown at full size (never zoomed above 1).
        .scaleEffect(hovered ? 1 : 0.94)
    }
}

/// Points after each round: every player's line, what they touched or did and what it was worth (Kelvin,
/// 2026-12-11: "include what was touched and the points added or deducted"), then the round's points and the
/// running score. The lines come from the round's results (`RoundResult.lines`) and add up to the round's points.
struct ScoreboardOverlay: View {
    @ObservedObject var engine: GameEngine
    let scale: CGFloat
    var maxWidth: CGFloat = .infinity
    let title: String

    private let medals = ["🥇", "🥈", "🥉", "🎈"]
    static let plusGreen = Color(red: 0.05, green: 0.62, blue: 0.4)

    private var rowWidth: CGFloat { min(1160 * scale, maxWidth) }
    /// Room left for the lines once the medal, picture and score are in.
    private var linesWidth: CGFloat { max(160 * scale, rowWidth - 420 * scale) }

    var body: some View {
        VStack(spacing: 10 * scale) {
            PillBanner(text: title, size: 36 * scale, fill: Theme.sky)
            ForEach(Array(engine.scoreboardOrder.enumerated()), id: \.element) { rank, id in
                if let p = engine.players.first(where: { $0.id == id }) {
                    row(p, rank: rank)
                }
            }
        }
    }

    private func row(_ p: Player, rank: Int) -> some View {
        let lines = engine.snapshot?.results[p.id]?.lines ?? []
        return HStack(spacing: 14 * scale) {
            Text(medals[min(rank, medals.count - 1)]).font(.system(size: 36 * scale))
            AvatarView(player: p, size: 62 * scale)
            VStack(alignment: .leading, spacing: 6 * scale) {
                HStack(spacing: 10 * scale) {
                    Text(p.name).font(Theme.font(28 * scale, .black)).foregroundStyle(Theme.navy).lineLimit(1)
                    if p.cleanStreak == 2 {
                        Label("1 more clean: +\(GameEngine.fireBonus)!", systemImage: "flame.fill")
                            .font(Theme.font(17 * scale, .black)).foregroundStyle(.white)
                            .padding(.horizontal, 10 * scale).padding(.vertical, 3 * scale)
                            .background(Capsule().fill(Color.orange))
                            .fixedSize()
                    }
                }
                FlowLayout(spacing: 8 * scale, rowSpacing: 6 * scale) {
                    ForEach(Array(lines.enumerated()), id: \.offset) { k, line in
                        // The lines pop in one after another.
                        let shown = engine.elapsed > 0.25 + 0.15 * Double(k)
                        chip(line)
                            .scaleEffect(shown ? 1 : 0.5)
                            .opacity(shown ? 1 : 0)
                            .animation(Theme.bounce, value: shown)
                    }
                }
            }
            .frame(width: linesWidth, alignment: .leading)
            Spacer(minLength: 0)
            Text(Self.signed(p.lastDelta))
                .font(Theme.font(30 * scale, .black))
                .foregroundStyle(p.lastDelta > 0 ? Self.plusGreen : (p.lastDelta < 0 ? AvoidMark.red : Theme.navy.opacity(0.4)))
                .fixedSize()
            Text("\(p.score)")
                .font(Theme.font(40 * scale, .black))
                .foregroundStyle(.white)
                .frame(minWidth: 96 * scale)
                .padding(.vertical, 3 * scale)
                .background(Capsule().fill(p.color))
        }
        .padding(.horizontal, 20 * scale).padding(.vertical, 8 * scale)
        .frame(width: rowWidth)
        .partyCard(p.color, radius: 26 * scale, scale: scale)
    }

    /// One line: a picture of what was touched (or a symbol), what happened, and the points, green or red.
    private func chip(_ line: ScoreLine) -> some View {
        let color: Color = line.points > 0 ? Self.plusGreen : (line.points < 0 ? AvoidMark.red : Theme.navy.opacity(0.35))
        return HStack(spacing: 6 * scale) {
            if let art = line.art {
                Image(art).resizable().interpolation(.high).scaledToFit().frame(width: 30 * scale, height: 30 * scale)
            } else if let symbol = line.symbol {
                Image(systemName: symbol).font(.system(size: 18 * scale, weight: .black)).foregroundStyle(color)
                    .frame(width: 30 * scale, height: 30 * scale)
            }
            Text(line.text).font(Theme.font(19 * scale, .heavy)).foregroundStyle(Theme.navy).lineLimit(1).fixedSize()
            Text(Self.signed(line.points)).font(Theme.font(21 * scale, .black)).foregroundStyle(color).fixedSize()
        }
        .padding(.leading, 6 * scale).padding(.trailing, 12 * scale).padding(.vertical, 3 * scale)
        .background(Capsule().fill(Theme.navy.opacity(0.06)))
        .overlay(Capsule().stroke(color.opacity(0.9), lineWidth: 2.5 * scale))
    }

    static func signed(_ n: Int) -> String { n > 0 ? "+\(n)" : (n < 0 ? "−\(-n)" : "0") }
}

/// Lays its views out in rows, starting a new row when one is full (the points screen's lines).
struct FlowLayout: Layout {
    var spacing: CGFloat = 8
    var rowSpacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxW = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, rowH: CGFloat = 0, widest: CGFloat = 0
        for v in subviews {
            let s = v.sizeThatFits(.unspecified)
            if x > 0 && x + s.width > maxW {
                y += rowH + rowSpacing
                x = 0
                rowH = 0
            }
            widest = max(widest, x + s.width)
            x += s.width + spacing
            rowH = max(rowH, s.height)
        }
        return CGSize(width: min(widest, maxW), height: y + rowH)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, rowH: CGFloat = 0
        for v in subviews {
            let s = v.sizeThatFits(.unspecified)
            if x > bounds.minX && x + s.width > bounds.maxX {
                y += rowH + rowSpacing
                x = bounds.minX
                rowH = 0
            }
            v.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(s))
            x += s.width + spacing
            rowH = max(rowH, s.height)
        }
    }
}

/// The match is over. Like the staging screen, the camera is live and everyone can see themselves: the winner and
/// the final scores sit under see-through choice tiles along the top, and the main player's hand picks what's next
/// (see `GameEngine.updateResults`). Tiles can also be tapped on the phone in tabletop mode.
struct ResultsOverlay: View {
    @ObservedObject var engine: GameEngine
    let scale: CGFloat
    let size: CGSize
    @Environment(\.portraitLayout) private var portrait

    /// Present players first (only they can be crowned), then anyone who wandered off, still by score.
    private var ranked: [Player] {
        let present = Set(engine.presentForResults.map(\.id))
        let ordered = engine.scoreboardOrder.compactMap { id in engine.players.first { $0.id == id } }
        return ordered.filter { present.contains($0.id) } + ordered.filter { !present.contains($0.id) }
    }
    private var choices: [GameEngine.ResultsChoice] { engine.resultsChoices }
    /// The tiles are sized like the staging screen's game tiles.
    private var tileScale: CGFloat { scale * (portrait ? 0.62 : 0.56) }

    var body: some View {
        ZStack(alignment: .topLeading) {
            // Falling confetti over the camera, skipped while the phone is warm.
            if engine.heat == 0 {
                ConfettiView().opacity(0.85).allowsHitTesting(false)
            }
            ScreenHeader(text: "Final scores · " + (engine.isParty ? "Party Mode" : engine.modeTitle), scale: scale)
                .padding(.leading, 24 * scale)

            ForEach(Array(choices.enumerated()), id: \.element) { i, choice in
                let r = ResultsLayout.rect(i, count: choices.count, portrait: portrait)
                let hovered = engine.menuHover == i
                tile(choice, hovered: hovered)
                    .frame(width: r.width * size.width, height: r.height * size.height)
                    .position(x: r.midX * size.width, y: r.midY * size.height)
                    .onTapGesture { engine.chooseAfterResults(choice) }
            }

            if portrait {
                // Upright, the players' head tags fill the middle, so the winner sits right on top of the scores.
                VStack(spacing: 16 * scale) {
                    winner
                    scores
                }
                .frame(width: size.width, height: max(0, size.height - 138 * scale), alignment: .bottom)
            } else {
                winner
                    .frame(width: size.width)
                    .position(x: size.width / 2, y: size.height * 0.53)

                scores
                    .frame(width: size.width)
                    .position(x: size.width / 2, y: size.height - 136 * scale)
            }

            HintCard(text: engine.hint, scale: scale)
                .frame(width: size.width)
                .position(x: size.width / 2, y: size.height - 46 * scale)

            if let c = engine.menuCursor {
                HandPointer(color: engine.pointerColor,
                            progress: engine.menuHover != nil ? engine.menuHoverProgress : 0,
                            hold: engine.pickHold, scale: scale)
                    .position(x: c.x * size.width, y: c.y * size.height)
                    .allowsHitTesting(false)
            }
        }
        .frame(width: size.width, height: size.height)
        .animation(Theme.bounce, value: engine.menuHover)
    }

    private func tile(_ choice: GameEngine.ResultsChoice, hovered: Bool) -> some View {
        let progress = hovered ? engine.menuHoverProgress : 0
        let kind = engine.mode.kind
        switch choice {
        case .nextStage:
            let next = engine.nextStage
            return PickerTileView(title: "Next stage", subtitle: next.map { "Stage \($0.number): \($0.title)" } ?? "",
                                  art: next?.art ?? kind.art, colors: next?.colors ?? [Theme.sun, Color(red: 1, green: 0.5, blue: 0.2)],
                                  scale: tileScale, hovered: hovered, progress: progress, time: engine.clock)
        case .playAgain:
            return PickerTileView(title: "Play again",
                                  subtitle: engine.isParty ? "3 new random games" : "\(kind.title), fresh scores",
                                  art: engine.isParty ? "TileParty" : kind.art,
                                  colors: engine.isParty ? [Theme.sun, Theme.coral] : kind.colors,
                                  scale: tileScale, hovered: hovered, progress: progress, time: engine.clock)
        case .pickGame:
            return PickerTileView(title: "Pick a game", subtitle: "Back to the game picker", art: "TileArcade",
                                  colors: [Theme.mint, Color(red: 0.25, green: 0.6, blue: 1)],
                                  scale: tileScale, hovered: hovered, progress: progress, time: engine.clock)
        case .finish:
            return PickerTileView(title: "Finish", subtitle: "Title screen, camera off", art: "TileFlag",
                                  colors: [Color(red: 0.55, green: 0.4, blue: 1), Theme.navy],
                                  scale: tileScale, hovered: hovered, progress: progress, time: engine.clock)
        }
    }

    private var headline: String {
        guard let w = ranked.first else { return "Match over!" }
        if ranked.count == 1 { return "Great game, \(w.name)!" }
        if ranked[1].score == w.score { return "It's a tie!" }
        return "\(w.name) wins!"
    }

    private var winner: some View {
        VStack(spacing: 6 * scale) {
            HStack(spacing: 10 * scale) {
                Text("👑").font(.system(size: 54 * scale))
                PillBanner(text: headline, size: 52 * scale)
            }
            if let stars = engine.lastStars {
                HStack(spacing: 6 * scale) {
                    ForEach(0..<3, id: \.self) { k in
                        Image(systemName: "star.fill").foregroundStyle(k < stars ? Theme.sun : Color.white.opacity(0.45))
                    }
                    Text("Stage \(engine.stage.number) cleared!").foregroundStyle(Theme.sun)
                }
                .font(Theme.font(30 * scale, .black))
                .outlined(Theme.navy, width: 2 * scale)
            }
        }
    }

    /// Everyone's final score in rank order: one row on a wide screen, two per row when upright.
    private var scores: some View {
        let list = Array(ranked.enumerated())
        let perRow = portrait ? 2 : 4
        let rows = stride(from: 0, to: list.count, by: perRow).map { Array(list[$0..<min(list.count, $0 + perRow)]) }
        return VStack(spacing: 12 * scale) {
            ForEach(rows.indices, id: \.self) { i in
                HStack(spacing: 14 * scale) {
                    ForEach(rows[i], id: \.element.id) { r, p in scoreCard(rank: r, player: p) }
                }
            }
        }
    }

    private func scoreCard(rank r: Int, player p: Player) -> some View {
        HStack(spacing: 10 * scale) {
            Text(["1st", "2nd", "3rd", "4th"][min(r, 3)])
                .font(Theme.font(24 * scale, .black))
                .foregroundStyle(r == 0 ? Theme.sun : .white)
                .outlined(Theme.navy, width: 2 * scale)
                .frame(width: 52 * scale)
            AvatarView(player: p, size: 54 * scale)
            VStack(alignment: .leading, spacing: 0) {
                Text(p.name).font(Theme.font(18 * scale, .heavy)).lineLimit(1).minimumScaleFactor(0.8)
                Text("\(p.score)").font(Theme.font(30 * scale, .black))
            }
            .foregroundStyle(Theme.navy)
            Spacer(minLength: 0)
        }
        .padding(.leading, 8 * scale).padding(.trailing, 14 * scale).padding(.vertical, 6 * scale)
        .frame(width: 250 * scale)
        .background(RoundedRectangle(cornerRadius: 26 * scale).fill(p.color.opacity(0.55)))
        .partyCard(p.color, radius: 26 * scale, scale: scale * 0.6)
        .opacity(p.isAway ? 0.5 : 1)
    }
}
