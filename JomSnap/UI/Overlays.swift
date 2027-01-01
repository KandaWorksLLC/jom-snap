import SwiftUI

// Screens that take over the whole picture: messages, pause, the snapshot with its points, and the winner.

struct MessageCard: View {
    let scale: CGFloat
    let title: String
    let text: String

    var body: some View {
        GeometryReader { g in
            ZStack {
                Backdrop(name: g.size.height > g.size.width ? "WorldTall" : "WorldDusk", size: g.size)
                VStack(spacing: 14 * scale) {
                    Text(title).font(Theme.font(44 * scale, .black)).foregroundStyle(Theme.ink)
                    Text(text).font(Theme.font(24 * scale, .heavy)).foregroundStyle(Theme.soft)
                }
                .multilineTextAlignment(.center)
                .padding(40 * scale)
                .frame(maxWidth: min(900 * scale, g.size.width - 40 * scale))
                .panel(radius: 40 * scale, depth: 8 * scale)
            }
            .frame(width: g.size.width, height: g.size.height)
        }
    }
}

struct PausedOverlay: View {
    var by: String?
    let scale: CGFloat

    var body: some View {
        ZStack {
            Theme.ink.opacity(0.6)
            VStack(spacing: 14 * scale) {
                Image(systemName: "pause.fill")
                    .font(.system(size: 58 * scale, weight: .black))
                    .foregroundStyle(.white)
                    .frame(width: 124 * scale, height: 124 * scale)
                    .background(Circle().fill(Theme.red))
                Text("Paused").font(Theme.font(60 * scale, .black)).foregroundStyle(Theme.ink)
                if let by {
                    Text("by \(by)").font(Theme.font(26 * scale, .heavy)).foregroundStyle(Theme.soft)
                }
                Text("Raise both hands to carry on")
                    .font(Theme.font(28 * scale, .black)).foregroundStyle(Theme.ink)
                    .padding(.horizontal, 26 * scale)
                    .frame(height: 54 * scale)
                    .background(Capsule().fill(Theme.well))
                    .padding(.top, 8 * scale)
            }
            .fixedSize()
            .padding(.horizontal, 56 * scale)
            .padding(.vertical, 38 * scale)
            .panel(radius: 52 * scale, depth: 10 * scale)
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
            HStack(spacing: 14 * scale) {
                ZStack {
                    HoldRing(progress: prog, color: Theme.red, width: 8 * scale)
                    Image(systemName: "pause.fill")
                        .font(.system(size: 20 * scale, weight: .black)).foregroundStyle(Theme.ink)
                }
                .frame(width: 58 * scale, height: 58 * scale)
                VStack(alignment: .leading, spacing: 0) {
                    Text("Pausing...").font(Theme.font(26 * scale, .black)).foregroundStyle(Theme.ink)
                    Text("\(host.name), drop your arms to keep playing")
                        .font(Theme.font(17 * scale, .heavy)).foregroundStyle(Theme.soft)
                }
            }
            .padding(.leading, 10 * scale).padding(.trailing, 28 * scale).padding(.vertical, 9 * scale)
            .panel(radius: 38 * scale, depth: 7 * scale)
            .padding(.top, 112 * scale)
            .frame(maxHeight: .infinity, alignment: .top)
            .allowsHitTesting(false)
            .transition(.opacity)
        }
    }
}

/// One of a game's 10 stages on the stage picker: its picture, number, name and stars.
struct StageTile: View {
    let stage: GameStage
    let earned: Int
    let scale: CGFloat
    let ring: Color?

    var body: some View {
        PickTile(title: stage.title, art: stage.kind.art, scale: scale, ring: ring)
            .overlay(alignment: .topLeading) {
                Text("\(stage.number)")
                    .font(Theme.font((ring == nil ? 21 : 28) * scale, .black)).foregroundStyle(.white)
                    .frame(minWidth: (ring == nil ? 36 : 46) * scale, minHeight: (ring == nil ? 36 : 46) * scale)
                    .background(Capsule().fill(Theme.ink))
                    .padding(12 * scale)
            }
            .overlay(alignment: .topTrailing) {
                // What this world throws at you.
                Image(stage.art)
                    .resizable().interpolation(.high).scaledToFit()
                    .frame(width: (ring == nil ? 58 : 84) * scale, height: (ring == nil ? 58 : 84) * scale)
                    .padding(10 * scale)
                    .opacity(stage.art == stage.kind.art ? 0 : 1)
            }
            .overlay(alignment: .bottom) {
                HStack(spacing: 3 * scale) {
                    ForEach(0..<3, id: \.self) { k in
                        Image(systemName: "star.fill").foregroundStyle(k < earned ? Theme.sun : Theme.track)
                    }
                }
                .font(.system(size: (ring == nil ? 15 : 19) * scale, weight: .black))
                .padding(.horizontal, 10 * scale)
                .frame(height: (ring == nil ? 25 : 31) * scale)
                .background(Capsule().fill(Color.white))
                .padding(.bottom, (ring == nil ? 32 : 44) * scale)
            }
    }
}

/// The snapshot as a big instant print, and a card for every player with what they touched or did and what it was
/// worth (Kelvin, 2026-12-11: "include what was touched and the points added or deducted"). The lines come from the
/// round's results (`RoundResult.lines`) and add up to the round's points.
struct ScoreboardOverlay: View {
    @ObservedObject var engine: GameEngine
    let scale: CGFloat
    let size: CGSize
    @Environment(\.portraitLayout) private var portrait

    /// Dark enough to read on white.
    static let plus = Color(red: 0.06, green: 0.45, blue: 0.22)
    static let minus = Color(red: 0.77, green: 0.137, blue: 0.10)

    private var order: [Player] { engine.scoreboardOrder.compactMap { id in engine.players.first { $0.id == id } } }

    var body: some View {
        ZStack {
            Theme.red
            ForEach(0..<3, id: \.self) { k in
                Circle().stroke(Theme.redLip.opacity(0.35), lineWidth: 46 * scale)
                    .frame(width: CGFloat(820 + k * 250) * scale, height: CGFloat(820 + k * 250) * scale)
            }
            if portrait {
                VStack(spacing: 34 * scale) {
                    print(width: size.width - 70 * scale, height: size.height * 0.5)
                    VStack(spacing: 18 * scale) { ForEach(order) { card($0) } }
                }
                .padding(.horizontal, 28 * scale)
                .padding(.top, 40 * scale)
            } else {
                VStack(spacing: 26 * scale) {
                    print(width: size.width * 0.7, height: size.height - 250 * scale)
                    HStack(alignment: .top, spacing: 16 * scale) { ForEach(order) { card($0) } }
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: CGFloat(max(2, order.count)) * 400 * scale)
                }
                .padding(.horizontal, 30 * scale)
            }
        }
        .frame(width: size.width, height: size.height)
        .clipped()
    }

    @ViewBuilder private func print(width: CGFloat, height: CGFloat) -> some View {
        if let snap = engine.snapshot {
            let aspect = CGFloat(snap.image.width) / CGFloat(max(1, snap.image.height))
            let edge = 14 * scale, foot = 56 * scale
            let w = min(width - 2 * edge, (height - edge - foot) * aspect)
            VStack(spacing: 0) {
                SnapshotCard(snapshot: snap, players: engine.players, settings: engine.settings, labels: false)
                    .frame(width: w, height: w / aspect)
                    .clipShape(RoundedRectangle(cornerRadius: 6 * scale))
                HStack(alignment: .firstTextBaseline) {
                    Text("Snap!").font(Theme.font(36 * scale, .black)).foregroundStyle(Theme.ink)
                    Spacer()
                    Text("Round \(engine.round + 1) of \(engine.totalRounds)")
                        .font(Theme.font(22 * scale, .heavy)).foregroundStyle(Theme.soft)
                }
                .lineLimit(1)
                .padding(.horizontal, 8 * scale)
                .frame(width: w, height: foot)
            }
            .padding([.horizontal, .top], edge)
            .background(RoundedRectangle(cornerRadius: 16 * scale, style: .continuous).fill(Color.white))
            .shadow(color: Color(red: 0.3, green: 0, blue: 0).opacity(0.4), radius: 26 * scale, x: 0, y: 16 * scale)
            .rotationEffect(.degrees(-1.4))
        }
    }

    private func card(_ p: Player) -> some View {
        let lines = Array((engine.snapshot?.results[p.id]?.lines ?? []).prefix(4))
        return VStack(alignment: .leading, spacing: 6 * scale) {
            HStack(alignment: .top, spacing: 12 * scale) {
                BuddyView(slot: p.slot, size: 58 * scale, border: false)
                VStack(alignment: .leading, spacing: 3 * scale) {
                    Text(p.name).font(Theme.font(25 * scale, .black)).foregroundStyle(Theme.ink)
                        .lineLimit(1).minimumScaleFactor(0.6)
                    // Upright, the card is as wide as the screen, so the lines fit beside the buddy.
                    if portrait { lineList(lines, wraps: lines.count <= 3, spread: false) }
                }
                Spacer(minLength: 0)
                VStack(alignment: .trailing, spacing: 0) {
                    // The round out of 10, and the game so far: the average of the rounds, also out of 10.
                    Text(p.lastDelta.text)
                        .font(Theme.font(44 * scale, .black))
                        .foregroundStyle(Theme.ink)
                    Text("Overall \(p.score.text)").font(Theme.font(16 * scale, .heavy)).foregroundStyle(Theme.soft)
                }
                .fixedSize()
            }
            // Side by side the cards are narrow, and the points with their decimals squeezed the lines to an
            // unreadable size: here they take the card's whole width under the name.
            if !portrait { lineList(lines, wraps: false, spread: true) }
        }
        .padding(.horizontal, 14 * scale)
        .padding(.vertical, 11 * scale)
        // Side by side, every card is as tall as the tallest.
        .frame(maxWidth: .infinity, minHeight: (portrait ? 96 : 138) * scale, maxHeight: portrait ? nil : .infinity,
               alignment: .topLeading)
        .panel(lip: Theme.redLip, radius: 30 * scale, depth: 8 * scale)
    }

    /// The round's lines, popping in one after another. Spread, the points line up along the card's right edge.
    private func lineList(_ lines: [ScoreLine], wraps: Bool, spread: Bool) -> some View {
        VStack(alignment: .leading, spacing: 3 * scale) {
            ForEach(Array(lines.enumerated()), id: \.offset) { k, line in
                let shown = engine.elapsed > 0.25 + 0.15 * Double(k)
                row(line, wraps: wraps, spread: spread)
                    .opacity(shown ? 1 : 0)
                    .animation(Theme.bounce, value: shown)
            }
        }
    }

    /// One line: a picture of what was touched (or a symbol), what happened, and the points.
    /// A long line may take two rows when the card has room for it.
    private func row(_ line: ScoreLine, wraps: Bool, spread: Bool) -> some View {
        let color: Color = line.points > 0 ? Self.plus : (line.points < 0 ? Self.minus : Theme.soft)
        return HStack(spacing: 6 * scale) {
            if let art = line.art {
                Image(art).resizable().interpolation(.high).scaledToFit().frame(width: 22 * scale, height: 22 * scale)
            } else if let symbol = line.symbol {
                Image(systemName: symbol).font(.system(size: 14 * scale, weight: .black)).foregroundStyle(color)
                    .frame(width: 22 * scale, height: 22 * scale)
            }
            Text(line.text).foregroundStyle(Theme.soft).lineLimit(wraps ? 2 : 1).minimumScaleFactor(wraps ? 0.8 : 0.6)
                .fixedSize(horizontal: false, vertical: wraps)
            if spread { Spacer(minLength: 4 * scale) }
            Text(line.points.signed).foregroundStyle(color).fixedSize()
        }
        .font(Theme.font(17 * scale, .heavy))
    }

}

/// The match is over: everyone's best snap stands on the winners' podium with their buddy and points, and the main
/// player's hand picks what's next from the buttons along the bottom (see `GameEngine.updateResults`).
struct ResultsOverlay: View {
    @ObservedObject var engine: GameEngine
    let scale: CGFloat
    let size: CGSize
    @Environment(\.portraitLayout) private var portrait
    @Environment(\.topCutout) private var cutout

    /// Where each place is in the podium picture (0...1): the top of the block and the middle of its front. Written
    /// down when the scene is rendered (tools/art/nightmarket/scenes/w_podium.py).
    private static let spots: [(top: CGPoint, label: CGPoint)] = [
        (top: CGPoint(x: 0.4023, y: 0.4936), label: CGPoint(x: 0.3981, y: 0.6582)),
        (top: CGPoint(x: 0.2081, y: 0.5848), label: CGPoint(x: 0.1950, y: 0.7054)),
        (top: CGPoint(x: 0.5971, y: 0.6411), label: CGPoint(x: 0.6015, y: 0.7347)),
        (top: CGPoint(x: 0.7906, y: 0.6849), label: CGPoint(x: 0.8043, y: 0.7576)),
    ]

    private var ranked: [Player] { engine.scoreboardOrder.compactMap { id in engine.players.first { $0.id == id } } }
    private var choices: [GameEngine.ResultsChoice] { engine.resultsChoices }

    var body: some View {
        ZStack(alignment: .topLeading) {
            Backdrop(name: portrait ? "WorldTall" : WorldArt.podium, size: size)
            if portrait { stacked } else { podium }
            // Falling confetti, skipped while the phone is warm.
            if engine.heat == 0 { ConfettiView() }
            // Beside the headline on a wide screen: under it, the stars covered the winner's picture.
            let top = portrait ? AnyLayout(VStackLayout(spacing: 12 * scale)) : AnyLayout(HStackLayout(spacing: 16 * scale))
            top {
                PillBanner(text: headline, size: 58 * scale)
                if let stars = engine.lastStars { starRow(stars) }
            }
            .frame(width: size.width)
            .padding(.top, portrait ? max(84 * scale, cutout + 10) : 20 * scale)

            ForEach(Array(choices.enumerated()), id: \.element) { i, choice in
                let r = ResultsLayout.rect(i, count: choices.count, portrait: portrait)
                button(choice, main: i == 0, ring: engine.menuHover == i ? engine.pointerColor : nil)
                    .frame(width: r.width * size.width, height: r.height * size.height)
                    .position(x: r.midX * size.width, y: r.midY * size.height)
                    .onTapGesture { engine.chooseAfterResults(choice) }
            }
            if let c = engine.menuCursor {
                HandPointer(slot: engine.pointerSlot, progress: engine.menuHover != nil ? engine.menuHoverProgress : 0, scale: scale)
                    .position(x: c.x * size.width, y: c.y * size.height)
            }
        }
        .frame(width: size.width, height: size.height)
        .animation(Theme.bounce, value: engine.menuHover)
    }

    private func button(_ choice: GameEngine.ResultsChoice, main: Bool, ring: Color?) -> some View {
        // Four in a row only fit when they are a little smaller.
        let s = scale * (portrait ? 0.8 : (choices.count > 3 ? 0.72 : 0.82))
        switch choice {
        case .nextStage: return BigButton(title: "Next stage", symbol: "play.fill", main: main, scale: s, ring: ring)
        case .playAgain: return BigButton(title: "Play again", symbol: "arrow.clockwise", main: main, scale: s, ring: ring)
        case .pickGame: return BigButton(title: "Pick a game", symbol: "square.grid.2x2.fill", main: main, scale: s, ring: ring)
        case .finish: return BigButton(title: "Finish", symbol: "house.fill", main: main, scale: s, ring: ring)
        }
    }

    private var headline: String {
        guard let w = ranked.first else { return "Match over!" }
        if ranked.count == 1 { return "Great game, \(w.name)!" }
        if ranked[1].score == w.score { return "It's a tie!" }
        return "\(w.name) wins!"
    }

    private func starRow(_ stars: Int) -> some View {
        HStack(spacing: 6 * scale) {
            ForEach(0..<3, id: \.self) { k in
                Image(systemName: "star.fill").font(.system(size: 26 * scale, weight: .black))
                    .foregroundStyle(k < stars ? Theme.sun : Theme.track)
            }
            Text("Stage \(engine.stage.number)").font(Theme.font(22 * scale, .black)).foregroundStyle(Theme.ink)
                .padding(.leading, 6 * scale)
        }
        .padding(.horizontal, 20 * scale)
        .frame(height: 44 * scale)
        .panel(radius: 22 * scale, depth: 5 * scale)
    }

    /// A point of the podium picture on this screen (the picture fills it, cropped at the edges).
    private func at(_ p: CGPoint) -> CGPoint {
        let w = max(size.width, size.height * 16 / 9), h = w * 9 / 16
        return CGPoint(x: size.width / 2 + (p.x - 0.5) * w, y: size.height / 2 + (p.y - 0.5) * h)
    }

    private var podium: some View {
        ZStack(alignment: .topLeading) {
            ForEach(Array(ranked.prefix(4).enumerated()), id: \.element.id) { i, p in place(i, p) }
        }
        .frame(width: size.width, height: size.height)
    }

    @ViewBuilder private func place(_ i: Int, _ p: Player) -> some View {
        let unit: CGFloat = max(size.width / 1280, size.height / 720)
        let top: CGPoint = at(Self.spots[i].top), label: CGPoint = at(Self.spots[i].label)
        let points: CGFloat = (i < 2 ? 44 : 34) * unit
        stand(p, first: i == 0, width: 150 * unit)
            .position(x: top.x, y: top.y - 88 * unit)
        Text(p.score.text)
            .font(Theme.font(points, .black))
            .foregroundStyle(i == 3 ? Color.white : Theme.ink)
            .position(label)
    }

    private func stand(_ p: Player, first: Bool, width w: CGFloat) -> some View {
        ZStack(alignment: .bottomTrailing) {
            Group {
                if let snap = engine.bestSnaps[p.id] {
                    PlayerPrint(snapshot: snap, id: p.id, width: w).rotationEffect(.degrees(p.slot % 2 == 0 ? -3 : 3))
                } else {
                    Color.clear.frame(width: w, height: w * 1.1)
                }
            }
            Image(PlayerPalette.buddy(p.slot).pal)
                .resizable().interpolation(.high).scaledToFit()
                .frame(width: w * 0.72, height: w * 0.72)
                .offset(x: w * 0.34, y: w * 0.12)
            if first {
                Image("Trophy")
                    .resizable().interpolation(.high).scaledToFit()
                    .frame(width: w * 0.6, height: w * 0.6)
                    .offset(x: -w * 0.72, y: w * 0.1)
            }
        }
        .opacity(p.isAway ? 0.6 : 1)
    }

    /// Upright: the winner's print, then everyone's points.
    private var stacked: some View {
        VStack(spacing: 34 * scale) {
            if let w = ranked.first { stand(w, first: true, width: 300 * scale) }
            VStack(spacing: 12 * scale) {
                ForEach(Array(ranked.enumerated()), id: \.element.id) { i, p in
                    HStack(spacing: 14 * scale) {
                        Text("\(i + 1)").font(Theme.font(28 * scale, .black)).foregroundStyle(Theme.soft).frame(width: 34 * scale)
                        BuddyView(slot: p.slot, size: 58 * scale, border: false)
                        Text(p.name).font(Theme.font(28 * scale, .black)).foregroundStyle(Theme.ink).lineLimit(1)
                        Spacer(minLength: 0)
                        Text(p.score.text).font(Theme.font(36 * scale, .black)).foregroundStyle(Theme.ink)
                    }
                    .padding(.horizontal, 20 * scale)
                    .frame(width: 520 * scale, height: 78 * scale)
                    .panel(radius: 34 * scale, depth: 7 * scale)
                }
            }
        }
        .frame(width: size.width, height: size.height * 0.96)
    }
}
