import SwiftUI

// Tug of War (Kelvin, 2026-12-30: "Remove rocket pump and replace it with tug war"). Two teams, one rope: pull on
// the beat together. Pulls are measured in each player's own body height and a team's pull is its average, so
// timing wins, not strength or numbers.

/// Everything the screen shows of a tug, separate from how it is drawn (`TugView`).
struct TugState {
    enum Call { case heave, down, superHeave }
    struct Puller {
        let id: Int
        /// -1 is the team on the left of the screen, 1 the one on the right.
        let side: Int
        /// The middle of this player's hands, when seen.
        var hands: CGPoint?
        /// How far the current pull has come, 0...1.
        var strength: Double
    }
    /// Where the flag is: -1 the left team has won it over their line, 1 the right team.
    var rope: Double
    var pullers: [Puller]
    /// Animals pulling for a team without players (one player alone), or nil.
    var rivals: (side: Int, sprite: String)?
    /// The next call, how close it is (0 far away, 1 now) and whether it's happening right now.
    var call: Call?
    var closeness: Double
    var now: Bool
    var slippery: Bool
    /// At the snapshot: which team won (-1, 1, or 0 for a tie).
    var winner: Int?
}

final class TugOfWarMode: GameMode {
    let kind = ModeKind.tugOfWar
    private(set) var telegraphDuration = 3.2
    private(set) var liveDuration = 13.0
    var quietLiveHUD: Bool { true }
    /// The calls go on to the end, so "Joooom" only stretches over the last moments.
    var jomFrom: Double { max(0, liveDuration - 1.5) }

    /// The animals that pull against a player who is alone, one kind per world.
    static let rivals = ["PetElephant", "PetPig", "PetMonkey", "PetPolar", "PetTiger"]

    private struct Beat {
        let t: Double
        let call: TugState.Call
        var done = false
        /// How long before and after the call a move still counts.
        let before: Double
        let after: Double
    }
    private struct Sample { let t: Double; let pull: CGFloat?; let drop: CGFloat? }
    private struct Member {
        let side: Int
        let h: CGFloat
        /// Shoulder height when standing, so a crouch is measured against this player's own stance.
        var standing: CGFloat?
        var samples: [Sample] = []
        var hands: CGPoint?
        var head: CGPoint?
        var earned = 0.0
        /// Calls this player was in view for. A moment the camera missed never costs points.
        var chances = 0
        var strength = 0.0
        /// The word over their head after a call.
        var word: (text: String, good: Bool, at: Double)?
    }

    private var members: [Int: Member] = [:]
    private var beats: [Beat] = []
    private var rope = 0.0
    private var shown = 0.0
    private var slip = 1.0
    /// The players see and hear a call this much later on the TV.
    private var delay = 0.0
    private var rivalSide: Int?
    private var rivalSkill = 0.45
    private var sprite = "PetElephant"
    private var aspect: CGFloat = 16.0 / 9.0
    private var lastT = 0.0
    private var calledTo = -1
    private var announcer = true

    func startRound(_ ctx: RoundContext) {
        let i = max(0, min(9, ctx.level)), r = ctx.round
        aspect = ctx.aspect
        delay = max(0, ctx.settings.tvDelay)
        announcer = ctx.settings.announcer
        sprite = Self.rivals[i / 2]
        rivalSkill = min(0.9, 0.35 + 0.05 * Double(i) + 0.02 * Double(r))
        slip = i >= 6 ? 1.7 : 1
        rope = 0
        shown = 0
        lastT = 0
        calledTo = -1
        beats = Self.plan(stage: i, round: r)
        telegraphDuration = 3.0 + delay
        liveDuration = (beats.last?.t ?? 10) + delay + 1.1

        members = [:]
        let here = ctx.players.compactMap { p in p.pose.map { (id: p.id, pose: $0) } }.sorted { $0.pose.center.x < $1.pose.center.x }
        let sides = Self.teams(here.map { $0.pose.center.x })
        for (k, p) in here.enumerated() {
            members[p.id] = Member(side: sides[k], h: Judge.bodyHeight(p.pose, aspect: aspect, fallback: ctx.unit),
                                   standing: p.pose.shoulderMid?.y, head: p.pose.head)
        }
        rivalSide = here.count == 1 ? -sides[0] : nil
    }

    /// Teams by where people stand (`xs` from left to right): two against two, or with three players the one in
    /// the middle joins whoever is nearer.
    static func teams(_ xs: [CGFloat]) -> [Int] {
        switch xs.count {
        case 0: return []
        case 1: return [xs[0] <= 0.5 ? -1 : 1]
        case 3: return [-1, xs[1] - xs[0] <= xs[2] - xs[1] ? -1 : 1, 1]
        default: return xs.indices.map { $0 < xs.count / 2 ? -1 : 1 }
        }
    }

    /// The calls of a round. A new idea every two stages: crouches, super heaves, mud, a double-time finish.
    private static func plan(stage i: Int, round r: Int) -> [Beat] {
        let gap = max(1.05, 1.5 - 0.04 * Double(i) - 0.03 * Double(r))
        var calls: [TugState.Call] = Array(repeating: .heave, count: 8)
        // Never first (everyone has to feel the pull once) and never two in a row.
        let spots = [2, 4, 6].shuffled()
        let downs = i < 2 ? 0 : (i < 5 ? 1 + r % 2 : (i < 7 ? 2 : 3))
        for k in spots.prefix(downs) { calls[k] = .down }
        if i >= 4 { calls[7] = .superHeave }
        if i >= 5 { calls[[3, 5].randomElement() ?? 3] = .superHeave }
        var out: [Beat] = []
        var t = 1.5
        for (k, c) in calls.enumerated() {
            // Stage 9 on: the last three come almost twice as fast.
            let fast = i >= 8 && k >= 5
            let step = fast ? 0.85 : gap
            if k > 0 { t += step }
            out.append(Beat(t: t, call: c, before: min(0.45, step * 0.45), after: min(0.45, step * 0.5)))
        }
        return out
    }

    // MARK: Playing

    func tick(phase: RoundPhase, elapsed: Double, players: [Player]) {
        for p in players {
            guard var m = members[p.id] else { continue }
            defer { members[p.id] = m }
            guard let pose = p.pose else {
                m.hands = nil
                continue
            }
            let hands = [pose[.leftWrist], pose[.rightWrist]].compactMap { $0 }
            m.head = pose.head ?? m.head
            m.hands = hands.isEmpty ? nil : CGPoint(x: hands.map(\.x).reduce(0, +) / CGFloat(hands.count),
                                                   y: hands.map(\.y).reduce(0, +) / CGFloat(hands.count))
            let shoulder = pose.shoulderMid?.y
            if let y = shoulder {
                // Follows slowly, and up faster than down, so a crouch isn't taken for the new normal.
                if let s = m.standing { m.standing = s + (y - s) * (y < s ? 0.1 : 0.01) } else { m.standing = y }
            }
            guard phase == .live else { continue }
            // Towards your own side counts up: hands pulled in, or the whole body stepping back with the rope.
            let pull = m.hands.map { CGFloat(m.side) * $0.x * aspect / m.h }
            let drop = shoulder.flatMap { y in m.standing.map { (y - $0) / m.h } }
            m.samples.append(Sample(t: elapsed, pull: pull, drop: drop))
            m.samples.removeAll { $0.t < elapsed - 1.6 }
            m.strength = Double(min(1, Self.rise(m.samples.filter { $0.t > elapsed - 0.5 }.compactMap(\.pull)) / 0.22))
        }
        guard phase == .live else { return }
        let dt = max(0, min(0.2, elapsed - lastT))
        lastT = elapsed
        if let k = beats.lastIndex(where: { elapsed >= $0.t }), k > calledTo {
            calledTo = k
            SoundFX.shared.beat(accent: beats[k].call != .down)
            if announcer { SoundFX.shared.say(beats[k].call == .down ? "Down!" : "Heave!") }
        }
        for k in beats.indices where !beats[k].done && elapsed >= beats[k].t + delay + beats[k].after {
            beats[k].done = true
            settle(beats[k], now: elapsed)
        }
        shown += (rope - shown) * min(1, dt * 6)
    }

    /// The biggest move upwards in a row of values.
    static func rise(_ v: [CGFloat]) -> CGFloat {
        var low = CGFloat.infinity, best: CGFloat = 0
        for x in v {
            low = min(low, x)
            best = max(best, x - low)
        }
        return best
    }

    /// The moment half way through the biggest pull.
    private static func middle(of list: [Sample]) -> Double {
        var low = CGFloat.infinity, lowAt = 0.0, best: CGFloat = -1, at = 0.0
        for s in list {
            guard let x = s.pull else { continue }
            if x < low { low = x; lowAt = s.t }
            if x - low > best { best = x - low; at = (lowAt + s.t) / 2 }
        }
        return at
    }

    /// Marks everyone's move for one call and moves the rope.
    private func settle(_ b: Beat, now: Double) {
        let from = b.t + delay - b.before, to = b.t + delay + b.after
        var marks: [Int: [Double]] = [:]
        for id in members.keys.sorted() {
            guard var m = members[id] else { continue }
            let mine = m.samples.filter { $0.t >= from && $0.t <= to }
            let values = b.call == .down ? mine.compactMap(\.drop) : mine.compactMap(\.pull)
            // Too little seen to be fair: this call doesn't count for them.
            guard values.count >= 4 else { continue }
            let size: CGFloat, full: CGFloat, half: CGFloat
            if b.call == .down { size = values.max() ?? 0; full = 0.1; half = 0.05 } else { size = Self.rise(values); full = 0.2; half = 0.11 }
            var mark = size >= full ? 1.0 : (size >= half ? 0.5 : 0)
            // A pull has to land on the call: waving the arms about all the time only gets half.
            if b.call != .down, mark == 1, abs(Self.middle(of: mine) - (b.t + delay)) > min(0.28, b.after * 0.65) { mark = 0.5 }
            m.chances += 1
            m.earned += mark
            m.word = (mark == 1 ? "GREAT!" : (mark > 0 ? "GOOD" : (b.call == .down ? "SLIP!" : "MISSED")), mark > 0, now)
            members[id] = m
            marks[m.side, default: []].append(mark)
        }
        if let side = rivalSide { marks[side] = [min(1, max(0, rivalSkill + Double.random(in: -0.25...0.25)))] }
        guard !marks.isEmpty else { return }
        func team(_ side: Int) -> Double {
            guard let list = marks[side], !list.isEmpty else { return 0.5 }
            return list.reduce(0, +) / Double(list.count)
        }
        let left = team(-1), right = team(1)
        if b.call == .down {
            // Whoever stays up slides towards the other team.
            rope += 0.16 * slip * ((1 - left) - (1 - right))
        } else {
            // A whole team pulling at the same moment pulls harder.
            func power(_ v: Double) -> Double { v >= 1 ? 1.25 : v }
            rope += 0.24 * (b.call == .superHeave ? 2 : 1) * (power(right) - power(left))
        }
        rope = max(-1, min(1, rope))
        if marks.values.contains(where: { $0.contains(1) }) { SoundFX.shared.good() }
    }

    private var winner: Int { abs(rope) < 0.06 ? 0 : (rope < 0 ? -1 : 1) }

    var tally: [Int: Int] { members.mapValues { Self.timing($0) } }

    /// Up to 6 points for the share of calls done on time. Shown live as it grows.
    private static func timing(_ m: Member) -> Int { m.chances == 0 ? 0 : Int((6 * m.earned / Double(max(8, m.chances))).rounded()) }

    /// The same at the end, out of the calls the camera saw.
    private static func finalTiming(_ m: Member) -> Int { m.chances == 0 ? 0 : Int((6 * m.earned / Double(m.chances)).rounded()) }

    func items(phase: RoundPhase, progress: Double) -> [DrawItem] {
        let next = phase == .live ? beats.first { !$0.done } : nil
        var close = 0.0, now = false
        if let next {
            let left = next.t - lastT
            close = max(0, min(1, 1 - left / 1.0))
            now = left <= 0
        }
        let state = TugState(rope: phase == .frozen ? rope : shown,
                             pullers: members.sorted { $0.key < $1.key }.map {
                                 .init(id: $0.key, side: $0.value.side, hands: $0.value.hands, strength: $0.value.strength)
                             },
                             rivals: rivalSide.map { ($0, sprite) }, call: next?.call, closeness: close, now: now,
                             slippery: slip > 1, winner: phase == .frozen ? winner : nil)
        var out: [DrawItem] = [.tug(state)]
        if phase == .live {
            for (_, m) in members.sorted(by: { $0.key < $1.key }) {
                guard let w = m.word, lastT - w.at < 0.7, let head = m.head else { continue }
                out.append(.popText(center: CGPoint(x: head.x, y: max(0.08, head.y - 0.12 - 0.05 * CGFloat(lastT - w.at))),
                                    text: w.text, good: w.good, size: 0.09))
            }
        }
        return out
    }

    // MARK: Points

    func judge(poses: [Int: Pose], outlines: [Int: [CGPoint]], players: [Player], settings: GameSettings) -> [Int: RoundResult] {
        var out: [Int: RoundResult] = [:]
        for p in players {
            guard let m = members[p.id], m.chances > 0 || poses[p.id] != nil else {
                out[p.id] = RoundResult.notSeen
                continue
            }
            var r = RoundResult()
            r.streakEligible = true
            let timing = Self.finalTiming(m)
            r.lines = [ScoreLine("Pulled on the beat", timing, symbol: "metronome.fill")]
            let team = winner == 0 ? 1 : (winner == m.side ? 2 : 0)
            r.lines.append(ScoreLine(winner == 0 ? "The rope is tied" : (team == 2 ? "Your team won the rope" : "The other team won the rope"),
                                     team, symbol: "flag.fill"))
            var strong = false
            if let pose = poses[p.id], let y = pose.shoulderMid?.y, let s = m.standing {
                let hands = [pose[.leftWrist], pose[.rightWrist]].compactMap { $0 }
                strong = (y - s) / m.h >= 0.06 && !hands.isEmpty
                if strong { r.goodPoints = hands }
            }
            r.lines.append(ScoreLine(strong ? "Dug in low at the snap" : "Stood up at the snap", strong ? 2 : 0, symbol: "figure.strengthtraining.functional"))
            r.delta = timing + team + (strong ? 2 : 0)
            r.clean = timing >= 5
            r.note = team == 2 ? "Winners!" : (winner == 0 ? "So close!" : (timing >= 5 ? "Great pulling!" : "Good try!"))
            out[p.id] = r
        }
        return out
    }

    func banner(phase: RoundPhase) -> String {
        switch phase {
        case .telegraph: return "Grab the rope!"
        case .live: return calledTo >= beats.count - 1 ? "DIG IN LOW!" : "PULL TOGETHER!"
        case .frozen: return winner == 0 ? "A TIE!" : "WE HAVE A WINNER!"
        }
    }
}

// MARK: - Drawing

/// A plain look for the tug: mud pit, win lines, rope, flag and the next call. All of it comes from `TugState`,
/// so the game's new look can replace this view without touching the rules.
struct TugView: View {
    let state: TugState
    let time: Double
    let scale: CGFloat

    private static let left = Color(red: 1, green: 0.38, blue: 0.42)
    private static let right = Color(red: 0.25, green: 0.6, blue: 1)
    /// How far from the middle each win line is, as a share of the width.
    private static let reach: CGFloat = 0.2

    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height
            let y = h * 0.6
            let flag = w * (0.5 + Self.reach * CGFloat(state.rope))
            ZStack {
                Ellipse()
                    .fill(Color(red: 0.42, green: 0.28, blue: 0.18).opacity(0.75))
                    .overlay(Ellipse().stroke(Color(red: 0.28, green: 0.18, blue: 0.11), lineWidth: 5 * scale))
                    .frame(width: w * Self.reach * 1.7, height: h * 0.1)
                    .position(x: w / 2, y: h * 0.9)
                line(Self.left, won: state.winner == -1, x: w * (0.5 - Self.reach), h: h)
                line(Self.right, won: state.winner == 1, x: w * (0.5 + Self.reach), h: h)
                rope(w: w, y: y, flag: flag)
                if let r = state.rivals {
                    ForEach(0..<2, id: \.self) { k in
                        Image(r.sprite)
                            .resizable()
                            .interpolation(.high)
                            .scaledToFit()
                            .frame(width: h * 0.26)
                            .rotationEffect(.degrees(Double(r.side) * (8 + 3 * sin(time * 3 + Double(k)))))
                            .position(x: w * (0.5 + CGFloat(r.side) * (0.3 + 0.13 * CGFloat(k))), y: h * 0.7)
                    }
                }
                Image(systemName: "flag.fill")
                    .font(.system(size: h * 0.1, weight: .black))
                    .foregroundStyle(Theme.sun)
                    .shadow(color: .black.opacity(0.4), radius: 4 * scale)
                    .position(x: flag + h * 0.03, y: y - h * 0.06)
                // Which way each player pulls, by their hands: the middle one of three needs to know their team.
                ForEach(state.pullers, id: \.id) { p in
                    if let at = p.hands, state.winner == nil {
                        Image(systemName: p.side < 0 ? "arrowshape.left.fill" : "arrowshape.right.fill")
                            .font(.system(size: h * 0.055, weight: .black))
                            .foregroundStyle(p.side < 0 ? Self.left : Self.right)
                            .outlined(.white, width: 2 * scale)
                            .position(x: at.x * w + CGFloat(p.side) * h * 0.08, y: at.y * h)
                    }
                }
                if let c = state.call { call(c, h: h).position(x: w / 2, y: h * 0.3) }
            }
        }
    }

    private func line(_ color: Color, won: Bool, x: CGFloat, h: CGFloat) -> some View {
        Capsule()
            .fill(color)
            .overlay(Capsule().stroke(.white, lineWidth: (won ? 5 : 2) * scale))
            .frame(width: (won ? 18 : 10) * scale, height: h * 0.42)
            .position(x: x, y: h * 0.68)
    }

    private func rope(w: CGFloat, y: CGFloat, flag: CGFloat) -> some View {
        Canvas { ctx, _ in
            var p = Path()
            p.move(to: CGPoint(x: -20, y: y))
            p.addLine(to: CGPoint(x: w + 20, y: y))
            let t = 20 * scale
            ctx.stroke(p, with: .color(Color(red: 0.42, green: 0.26, blue: 0.12)), lineWidth: t + 5 * scale)
            ctx.stroke(p, with: .color(Color(red: 0.88, green: 0.68, blue: 0.4)), lineWidth: t)
            // The twists move with the flag, so the rope is seen to slide.
            var twists = Path()
            let gap = 26 * scale
            var x = flag.truncatingRemainder(dividingBy: gap) - gap
            while x < w + gap {
                twists.move(to: CGPoint(x: x, y: y + t / 2))
                twists.addLine(to: CGPoint(x: x + 13 * scale, y: y - t / 2))
                x += gap
            }
            ctx.stroke(twists, with: .color(Color(red: 0.6, green: 0.4, blue: 0.2)), lineWidth: 4 * scale)
        }
    }

    private func call(_ c: TugState.Call, h: CGFloat) -> some View {
        let color: Color = c == .down ? Theme.mint : (c == .superHeave ? Theme.sun : Theme.coral)
        let size = h * 0.2
        return ZStack {
            // The ring closes on the button: move when they meet.
            Circle()
                .stroke(color, lineWidth: 8 * scale)
                .frame(width: size, height: size)
                .scaleEffect(1 + 1.1 * CGFloat(1 - state.closeness))
                .opacity(state.closeness > 0 ? 0.9 : 0)
            Circle()
                .fill(color)
                .overlay(Circle().stroke(.white, lineWidth: 5 * scale))
                .frame(width: size, height: size)
                .scaleEffect(state.now ? 1.15 : 1)
            VStack(spacing: 2 * scale) {
                Image(systemName: c == .down ? "arrow.down" : "arrow.left.and.right")
                    .font(.system(size: size * 0.32, weight: .black))
                Text(c == .down ? "DOWN!" : (c == .superHeave ? "SUPER!" : "HEAVE!"))
                    .font(Theme.font(size * 0.2, .black))
                    .fixedSize()
            }
            .foregroundStyle(.white)
            .shadow(color: .black.opacity(0.45), radius: 2 * scale)
        }
    }
}
