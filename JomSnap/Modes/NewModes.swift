import SwiftUI

// Three camera games added in 1.12 (Kelvin, 2026-12-11: "Add a few more full fledged camera based games"):
// Super Save, Pop-Up Pals and Rocket Pump. Like every game they have 10 stages and score a round from 0 to 10.

// MARK: - Super Save

/// What gets shot at the keepers in each world: Kenney models (CC0) rendered to PNG.
enum SaveBall: Int, CaseIterable {
    case golf, coconut, snowflake, fruit, meteor

    static func world(_ w: Int) -> SaveBall { SaveBall(rawValue: max(0, min(4, w))) ?? .golf }

    var sprites: [String] {
        switch self {
        case .golf: return ["BallRed", "BallBlue", "BallGreen"]
        case .coconut: return ["FoodCoconut"]
        case .snowflake: return ["Snowflake"]
        case .fruit: return ["FoodApple", "FoodOrange", "FoodLemon"]
        case .meteor: return ["SpaceMeteor"]
        }
    }

    var sprite: String { sprites[0] }
}

/// Every player keeps goal: shots fly in from far away and grow as they come; put a hand where each one lands.
/// Bombs (stage 5 on) must not be touched.
final class SuperSaveMode: GameMode {
    let kind = ModeKind.superSave
    private(set) var telegraphDuration = 2.6
    private(set) var liveDuration = 6.0
    var quietLiveHUD: Bool { true }

    /// One shot at one keeper. It flies from `from` (far away, small) to `target` (full size), arriving `arrive`
    /// seconds into the live part. A curve ball heads for `fake` first and bends to `target` late.
    private struct Shot {
        let keeper: Int
        let target: CGPoint
        let fake: CGPoint
        let from: CGPoint
        let launch: Double
        let arrive: Double
        let bomb: Bool
        let sprite: String
        /// true = saved (or a bomb left alone), false = missed (or a bomb touched); nil while in the air.
        var result: Bool?
        var at: CGPoint?
        var doneAt: Double = 0
    }
    private var shots: [Shot] = []
    private var radius: CGFloat = 0.05
    private var aspect: CGFloat = 16.0 / 9.0
    private var delay: Double = 0
    /// How long before a shot arrives its landing ring shows (none on the last stages: "Trick shots").
    private var ringLead: Double = 1.5
    private var liveT: Double = 0
    private var visible = CGRect(x: 0, y: 0, width: 1, height: 1)
    static let ballsEach = 5

    func startRound(_ ctx: RoundContext) {
        aspect = ctx.aspect
        visible = ctx.visibleRect
        delay = ctx.seenDelay
        liveT = 0
        let i = ctx.level, r = ctx.round
        let look = SaveBall.world(i / 2)
        telegraphDuration = 2.4 + ctx.settings.tvDelay
        // Quicker shots, closer together, stage by stage and round by round.
        let gap = max(0.5, 1.15 - 0.06 * Double(i) - 0.03 * Double(r))
        let flight = max(0.75, 1.5 - 0.07 * Double(i))
        radius = clamp(ctx.unit * 0.07, 0.03, 0.09)
        ringLead = i < 2 ? flight : (i < 8 ? 0.6 : 0)
        let bombs = i >= 4 ? (i >= 7 ? 2 : 1) : 0
        let pairs = i >= 6
        let curveChance = i >= 2 ? min(0.85, 0.25 + 0.08 * Double(i - 2)) : 0
        let reach: ClosedRange<CGFloat> = (i >= 1 ? 0.32 : 0.26)...(i >= 5 ? 0.55 : (i >= 1 ? 0.5 : 0.44))
        let (top, bottom) = ctx.playArea
        shots = []
        var last: Double = 0
        let keepers = ctx.players.filter { $0.pose != nil }
        for (n, p) in keepers.enumerated() {
            guard let pose = p.pose else { continue }
            let h = Judge.bodyHeight(pose, aspect: aspect, fallback: ctx.unit)
            let chest = pose.shoulderMid ?? pose.center
            func spot(side: CGFloat) -> CGPoint {
                // Around the upper body: out to the sides and up over the head.
                let a: CGFloat
                if side < 0 { a = CGFloat.random(in: (.pi * 0.9)...(.pi * 1.4)) }
                else if side > 0 { a = CGFloat.random(in: (.pi * 1.6)...(.pi * 2.1)) }
                else { a = CGFloat.random(in: (.pi * 0.95)...(.pi * 2.05)) }
                let d = h * CGFloat.random(in: reach)
                return visible.holding(CGPoint(x: clamp(chest.x + cos(a) * d / aspect, 0.04, 0.96),
                                               y: clamp(chest.y + sin(a) * d, top + 0.02, bottom - 0.04)))
            }
            var kinds = Array(repeating: false, count: Self.ballsEach) + Array(repeating: true, count: bombs)
            kinds.shuffle()
            // A bomb never comes first.
            if kinds.first == true, let k = kinds.firstIndex(of: false) { kinds.swapAt(0, k) }
            var t = 0.6 + 0.25 * Double(n)
            var k = 0
            while k < kinds.count {
                let two = pairs && k + 1 < kinds.count && Double.random(in: 0..<1) < 0.4
                let group = two ? [k, k + 1] : [k]
                for (g, idx) in group.enumerated() {
                    let target = spot(side: two ? (g == 0 ? -1 : 1) : 0)
                    let curvy = !kinds[idx] && Double.random(in: 0..<1) < curveChance
                    let fake = curvy ? visible.holding(CGPoint(x: clamp(target.x + (target.x < chest.x ? 1 : -1) * h * 0.3 / aspect, 0.04, 0.96), y: target.y)) : target
                    let from = CGPoint(x: 0.5 + (target.x - 0.5) * 0.25, y: max(0.02, top - 0.04))
                    let sprite = kinds[idx] ? "ItemBomb" : (look.sprites.randomElement() ?? look.sprite)
                    shots.append(Shot(keeper: p.id, target: target, fake: fake, from: from, launch: t, arrive: t + flight,
                                      bomb: kinds[idx], sprite: sprite))
                    last = max(last, t + flight)
                }
                t += gap * (two ? 1.5 : 1)
                k += group.count
            }
        }
        liveDuration = max(3, last + delay + 0.6)
    }

    /// Where a shot is at time t of the live part, and how big (it grows as it comes closer).
    private func place(_ s: Shot, _ t: Double) -> (CGPoint, CGFloat)? {
        guard t >= s.launch else { return nil }
        let f = min(1, (t - s.launch) / (s.arrive - s.launch))
        // Curve balls aim at the fake spot and bend to the real one late.
        let bend = CGFloat(smooth((f - 0.55) / 0.45))
        let aim = CGPoint(x: s.fake.x + (s.target.x - s.fake.x) * bend, y: s.fake.y + (s.target.y - s.fake.y) * bend)
        let e = CGFloat(f * f)
        let c = CGPoint(x: s.from.x + (aim.x - s.from.x) * e, y: s.from.y + (aim.y - s.from.y) * e)
        return (c, radius * (0.3 + 0.7 * CGFloat(f)))
    }

    func tick(phase: RoundPhase, elapsed: Double, players: [Player]) {
        guard phase == .live else { return }
        liveT = elapsed
        // Keepers react to what the TV shows, a moment behind.
        let seen = elapsed - delay
        for k in shots.indices where shots[k].result == nil {
            let s = shots[k]
            guard seen >= s.arrive - 0.12 else { continue }
            let pose = players.first(where: { $0.id == s.keeper })?.pose
            if s.bomb {
                let parts: [Joint] = [.leftWrist, .rightWrist, .leftElbow, .rightElbow, .nose]
                if let touch = parts.compactMap({ pose?[$0] }).first(where: { hdist($0, s.target, aspect) <= radius * 1.2 }) {
                    shots[k].result = false
                    shots[k].at = touch
                    shots[k].doneAt = elapsed
                    SoundFX.shared.hit()
                } else if seen >= s.arrive + 0.1 {
                    shots[k].result = true
                    shots[k].doneAt = elapsed
                }
            } else if let save = [Joint.leftWrist, .rightWrist].compactMap({ pose?[$0] }).first(where: { hdist($0, s.target, aspect) <= radius * 1.7 }) {
                shots[k].result = true
                shots[k].at = save
                shots[k].doneAt = elapsed
                SoundFX.shared.good()
            } else if seen >= s.arrive + 0.1 {
                shots[k].result = false
                shots[k].doneAt = elapsed
            }
        }
    }

    func items(phase: RoundPhase, progress: Double) -> [DrawItem] {
        var out: [DrawItem] = []
        let t: Double
        switch phase {
        case .telegraph: t = -1
        case .live: t = progress * liveDuration
        case .frozen: t = liveDuration
        }
        // Where the next balls will land, in the keeper's color.
        for s in shots where !s.bomb && s.result == nil {
            let show = phase == .telegraph ? s.launch < 1.2 : (ringLead > 0 && t >= s.arrive - ringLead && t <= s.arrive + delay + 0.1)
            if show { out.append(.target(center: s.target, radius: radius * 1.3, color: s.keeper, solid: phase != .telegraph)) }
        }
        guard t >= 0 else { return out }
        for s in shots {
            if let res = s.result {
                let since = t - s.doneAt
                guard since < 0.7 || phase == .frozen else { continue }
                let fade = phase == .frozen ? 1 : max(0, 1 - since / 0.7)
                if s.bomb {
                    if !res, let at = s.at { out.append(.popText(center: at, text: "BOOM! −2", good: false, size: radius * 2.2)) }
                } else if res, let at = s.at {
                    out.append(.sprite(name: s.sprite, center: at, size: radius * 2, alpha: fade, angle: 0))
                    out.append(.popText(center: CGPoint(x: at.x, y: at.y - radius * 1.6), text: "SAVE! +2", good: true, size: radius * 2.2))
                } else {
                    // A missed ball flies on past the keeper, growing and fading.
                    out.append(.sprite(name: s.sprite, center: s.target, size: radius * 2 * (1 + 0.8 * CGFloat(min(1, since / 0.7))),
                                       alpha: fade * 0.8, angle: since * 400))
                }
            } else if let pl = place(s, t) {
                // Bombs carry a "don't touch" mark, so nobody saves one by mistake.
                if s.bomb { out.append(.avoid(center: pl.0, size: pl.1 * 3.2)) }
                out.append(.sprite(name: s.sprite, center: pl.0, size: pl.1 * 2, alpha: 1, angle: (t - s.launch) * 360))
            }
        }
        return out
    }

    func judge(poses: [Int: Pose], outlines: [Int: [CGPoint]], players: [Player], settings: GameSettings) -> [Int: RoundResult] {
        var out: [Int: RoundResult] = [:]
        for p in players {
            let mine = shots.filter { $0.keeper == p.id }
            guard !mine.isEmpty else {
                out[p.id] = RoundResult.notSeen
                continue
            }
            var r = RoundResult()
            r.streakEligible = true
            let saves = mine.filter { !$0.bomb && $0.result == true }
            let missed = mine.filter { !$0.bomb && $0.result != true }
            let touched = mine.filter { $0.bomb && $0.result == false }
            // +2 a save (5 balls a round), -2 for touching a bomb.
            r.delta = Judge.capped(saves.count * 2 - touched.count * 2)
            let ball = mine.first { !$0.bomb }?.sprite ?? "BallRed"
            r.lines = [ScoreLine(saves.isEmpty ? "No saves" : Judge.count(saves.count, "1 save", "saves"), saves.count * 2, art: ball)]
            if !missed.isEmpty { r.lines.append(ScoreLine(Judge.count(missed.count, "1 ball got past you", "balls got past you"), 0, symbol: "xmark.circle.fill")) }
            if !touched.isEmpty { r.lines.append(ScoreLine(Judge.count(touched.count, "You touched a bomb", "bombs touched"), -touched.count * 2, art: "ItemBomb")) }
            r.clean = missed.isEmpty && touched.isEmpty
            r.goodPoints = saves.compactMap(\.at)
            r.hitPoints = touched.compactMap(\.at) + missed.map(\.target)
            r.note = r.clean ? "Clean sheet!" : (touched.isEmpty ? "\(saves.count) saves!" : "Touched a bomb!")
            out[p.id] = r
        }
        return out
    }

    func banner(phase: RoundPhase) -> String {
        switch phase {
        case .telegraph: return "Hands up, keepers!"
        case .live: return "SAVE IT!"
        case .frozen: return "SNAP!"
        }
    }
}

// MARK: - Pop-Up Pals

/// The pals that pop up in each world: Kenney models (CC0) rendered to PNG.
struct PalLook {
    let sprite: String

    static func world(_ w: Int) -> [PalLook] {
        let names: [[String]] = [
            ["PetBunny", "PetChick", "PetBee", "PetCaterpillar"],
            ["PetCow", "PetPig", "PetHog", "PetDog"],
            ["PetMonkey", "PetTiger", "PetParrot", "PetGiraffe"],
            ["PetCrab", "PetFish", "PetPenguin", "PetPolar"],
            ["SpaceUfoA", "SpaceAstro", "SpaceUfoB", "SpaceUfoC"],
        ]
        return names[max(0, min(4, w))].map { PalLook(sprite: $0) }
    }

    static let gold = "ItemCoin"
    static let spiky = "ItemSpikes"
}

/// Pals pop up around the players, a few at a time: bop them with a hand before they duck back down. A gold coin
/// is worth 3; spiky blocks (stage 4 on) cost 2.
final class PopUpPalsMode: GameMode {
    let kind = ModeKind.popUpPals
    private(set) var telegraphDuration = 2.6
    private(set) var liveDuration = 8.0
    var quietLiveHUD: Bool { true }

    private enum Kind { case pal, gold, spiky }
    private struct Pop {
        let center: CGPoint
        let up: Double
        let down: Double
        let kind: Kind
        let sprite: String
        var by: Int?
        var at: Double = 0
    }
    private var pops: [Pop] = []
    private var radius: CGFloat = 0.06
    private var aspect: CGFloat = 16.0 / 9.0
    private var delay: Double = 0
    private var visible = CGRect(x: 0, y: 0, width: 1, height: 1)

    func startRound(_ ctx: RoundContext) {
        aspect = ctx.aspect
        visible = ctx.visibleRect
        delay = ctx.seenDelay
        let i = ctx.level, r = ctx.round
        let looks = PalLook.world(i / 2)
        telegraphDuration = 2.4 + ctx.settings.tvDelay
        // Shorter pops stage by stage; two at a time from stage 3, three from stage 7.
        let upTime = max(0.65, 1.5 - 0.08 * Double(i) - 0.03 * Double(r))
        let together = i >= 6 ? 3 : (i >= 2 ? 2 : 1)
        let perPlayer = 9 + i / 3
        let spikes = i >= 3 ? Int((Double(perPlayer) * (i >= 5 ? 0.3 : 0.18)).rounded()) : 0
        radius = clamp(ctx.unit * 0.075 * (i >= 8 ? 0.85 : 1), 0.03, 0.1)
        // "Sneaky pals" (stage 9 on) pop up further out.
        let reach: ClosedRange<CGFloat> = i >= 8 ? 0.36...0.6 : 0.28...0.5
        let (top, bottom) = ctx.playArea
        pops = []
        var end: Double = 0
        let players = ctx.players.filter { $0.pose != nil }
        for (n, p) in players.enumerated() {
            guard let pose = p.pose else { continue }
            let h = Judge.bodyHeight(pose, aspect: aspect, fallback: ctx.unit)
            let chest = pose.shoulderMid ?? pose.center
            var kinds: [Kind] = [.gold]
            kinds += Array(repeating: Kind.pal, count: perPlayer - 1)
            kinds += Array(repeating: Kind.spiky, count: spikes)
            kinds.shuffle()
            if kinds.first != .pal, let k = kinds.firstIndex(of: .pal) { kinds.swapAt(0, k) }
            var t = 0.5 + 0.2 * Double(n)
            var k = 0
            while k < kinds.count {
                var placed: [CGPoint] = []
                for _ in 0..<min(together, kinds.count - k) {
                    var c = chest
                    for _ in 0..<12 {
                        let a = CGFloat.random(in: (.pi * 0.9)...(.pi * 2.1))
                        let d = h * CGFloat.random(in: reach)
                        c = visible.holding(CGPoint(x: clamp(chest.x + cos(a) * d / aspect, 0.05, 0.95),
                                                    y: clamp(chest.y + sin(a) * d, top + 0.03, bottom - 0.05)))
                        if !placed.contains(where: { hdist($0, c, aspect) < radius * 3 }) { break }
                    }
                    placed.append(c)
                    let kind = kinds[k]
                    let sprite = kind == .gold ? PalLook.gold : (kind == .spiky ? PalLook.spiky : (looks.randomElement()?.sprite ?? "PetBunny"))
                    pops.append(Pop(center: c, up: t, down: t + upTime, kind: kind, sprite: sprite))
                    end = max(end, t + upTime)
                    k += 1
                }
                t += upTime * 0.85 + 0.2
            }
        }
        liveDuration = max(3, end + delay + 0.4)
    }

    /// 0 in the hole, 1 fully up.
    private func rise(_ p: Pop, _ t: Double) -> Double {
        max(0, min(1, (t - p.up) / 0.15, (p.down - t) / 0.15))
    }

    func tick(phase: RoundPhase, elapsed: Double, players: [Player]) {
        guard phase == .live else { return }
        let seen = elapsed - delay
        let hands: [Joint] = [.leftWrist, .rightWrist]
        for k in pops.indices where pops[k].by == nil {
            let pop = pops[k]
            // Only while it's out of its hole, as players see it on the TV.
            guard seen >= pop.up + 0.1, seen <= pop.down else { continue }
            for p in players {
                guard let pose = p.pose else { continue }
                if hands.compactMap({ pose[$0] }).contains(where: { hdist($0, pop.center, aspect) <= radius * 1.4 }) {
                    pops[k].by = p.id
                    pops[k].at = elapsed
                    if pop.kind == .spiky { SoundFX.shared.hit() } else { SoundFX.shared.good() }
                    break
                }
            }
        }
    }

    private func label(_ k: Kind) -> String {
        switch k {
        case .pal: return "+1"
        case .gold: return "+3"
        case .spiky: return "OUCH −2"
        }
    }

    func items(phase: RoundPhase, progress: Double) -> [DrawItem] {
        let t: Double
        switch phase {
        case .telegraph: t = -1
        case .live: t = progress * liveDuration
        case .frozen: t = liveDuration
        }
        var out: [DrawItem] = []
        for p in pops {
            if let _ = p.by {
                let since = t - p.at
                guard since < 0.6 || phase == .frozen else { continue }
                out.append(.pal(center: p.center, radius: radius, sprite: p.sprite, rise: max(0, 1 - since / 0.6),
                                state: p.kind == .spiky ? 2 : 1))
                if since < 0.6 { out.append(.popText(center: CGPoint(x: p.center.x, y: p.center.y - radius * 1.8), text: label(p.kind), good: p.kind != .spiky, size: radius * 2)) }
            } else if phase == .telegraph {
                // The holes of the first pals.
                if p.up < 1.5 { out.append(.pal(center: p.center, radius: radius, sprite: p.sprite, rise: 0, state: 0)) }
            } else if t >= p.up - 0.4 && t <= p.down + 0.2 {
                // Spiky saws carry a "don't touch" mark while they're up.
                if p.kind == .spiky && rise(p, t) > 0.3 { out.append(.avoid(center: p.center, size: radius * 2.6)) }
                out.append(.pal(center: p.center, radius: radius, sprite: p.sprite, rise: rise(p, t), state: 0))
            }
        }
        return out
    }

    func judge(poses: [Int: Pose], outlines: [Int: [CGPoint]], players: [Player], settings: GameSettings) -> [Int: RoundResult] {
        var out: [Int: RoundResult] = [:]
        for p in players {
            let mine = pops.filter { $0.by == p.id }
            var r = RoundResult()
            guard poses[p.id] != nil || !mine.isEmpty else {
                out[p.id] = RoundResult.notSeen
                continue
            }
            r.streakEligible = true
            let pals = mine.filter { $0.kind == .pal }.count, golds = mine.filter { $0.kind == .gold }.count
            let spikes = mine.filter { $0.kind == .spiky }.count
            // +1 a pal, +3 the gold coin, -2 a spiky block, inside 0...10.
            r.delta = Judge.capped(pals + 3 * golds - 2 * spikes)
            let pal = mine.first { $0.kind == .pal }?.sprite ?? pops.first { $0.kind == .pal }?.sprite
            r.lines = [ScoreLine(pals == 0 ? "No pals bopped" : "Bopped " + Judge.count(pals, "1 pal", "pals"), pals, art: pal)]
            if golds > 0 { r.lines.append(ScoreLine(Judge.count(golds, "Gold coin", "gold coins"), 3 * golds, art: PalLook.gold)) }
            if spikes > 0 { r.lines.append(ScoreLine("Bopped " + Judge.count(spikes, "a spiky saw", "spiky saws"), -2 * spikes, art: PalLook.spiky)) }
            r.clean = spikes == 0 && r.delta >= 6
            r.goodPoints = mine.filter { $0.kind != .spiky }.map(\.center)
            r.hitPoints = mine.filter { $0.kind == .spiky }.map(\.center)
            r.note = spikes > 0 ? "Ouch, spiky!" : (r.delta >= 10 ? "Bop-tastic!" : "\(pals + golds) bops!")
            out[p.id] = r
        }
        return out
    }

    func banner(phase: RoundPhase) -> String {
        switch phase {
        case .telegraph: return pops.contains { $0.kind == .spiky } ? "Bop the pals, not the spikes!" : "Get your hands ready..."
        case .live: return "BOP THEM!"
        case .frozen: return "SNAP!"
        }
    }
}

// MARK: - Rocket Pump

/// Every player fuels a rocket by pumping their arms up and down, and tries to stop with the fuel in the green
/// zone when the snapshot comes. Rockets in the zone lift off.
final class RocketPumpMode: GameMode {
    let kind = ModeKind.rocketPump
    private(set) var telegraphDuration = 3.0
    private(set) var liveDuration = 6.0
    var quietLiveHUD: Bool { true }

    /// Rocket art (Kenney Space Kit parts, CC0, rendered to PNG), one per world.
    static let rockets = ["RocketA", "RocketB", "RocketA", "RocketB", "RocketA"]

    private struct Tank { var fuel: Double = 0; var lastL: CGFloat?; var lastR: CGFloat?; let h: CGFloat; let spot: CGPoint; let side: CGFloat }
    private var tanks: [Int: Tank] = [:]
    private var zoneMid: Double = 0.65
    private var zoneHalf: Double = 0.12
    /// Stage 7 on: how far the zone wanders up and down.
    private var zoneMove: Double = 0
    private var zonePhase: Double = 0
    /// Stage 5 on: fuel leaking out, per second.
    private var leak: Double = 0
    /// Fuel added per body height of hand movement.
    private var gain: Double = 0.09
    /// Stage 9 on: the gauges hide for the last moments ("Blind finish").
    private var blindFrom: Double?
    private var lastT: Double = 0
    private var aspect: CGFloat = 16.0 / 9.0
    private var sprite = "RocketA"
    private var visible = CGRect(x: 0, y: 0, width: 1, height: 1)
    /// When the snapshot was taken, seconds after the telegraph started (the planned end unless skipped).
    private var freezeAt: Double = .infinity

    func startRound(_ ctx: RoundContext) {
        aspect = ctx.aspect
        visible = ctx.visibleRect
        let i = ctx.level, r = ctx.round
        sprite = Self.rockets[max(0, min(4, i / 2))]
        telegraphDuration = 2.8 + ctx.settings.tvDelay
        liveDuration = max(4.0, 6.0 - 0.12 * Double(i) - 0.05 * Double(r))
        freezeAt = telegraphDuration + liveDuration
        // A smaller zone, harder pumping, leaks, a moving zone and a blind finish, stage by stage.
        zoneHalf = max(0.04, 0.12 - 0.01 * Double(i))
        zoneMid = Double.random(in: 0.45...(0.85 - zoneHalf))
        zoneMove = i >= 6 ? 0.08 + 0.01 * Double(i - 6) : 0
        zonePhase = Double.random(in: 0...6)
        leak = i >= 4 ? (i >= 5 ? 0.07 : 0.045) : 0
        gain = max(0.06, 0.095 - 0.004 * Double(i))
        blindFrom = i >= 8 ? liveDuration - 1.6 : nil
        lastT = 0
        tanks = [:]
        for p in ctx.players {
            guard let pose = p.pose else { continue }
            let h = Judge.bodyHeight(pose, aspect: aspect, fallback: ctx.unit)
            let head = pose.head ?? pose.center
            // The rocket stands over its player's head, as big as the room above the head allows: standing back
            // for the whole body puts heads near the top of the picture. (The drawing is 1.5 sizes tall.)
            let side = clamp(min(h * 0.34, (head.y - 0.02) / 1.5), 0.1, 0.3)
            let spot = visible.holding(CGPoint(x: clamp(head.x, 0.06, 0.94),
                                               y: clamp(head.y - side * 0.75 - 0.01, 0.02 + side * 0.75, 0.8)))
            tanks[p.id] = Tank(h: h, spot: spot, side: side)
        }
    }

    func setFreeze(at secondsIntoRound: Double) { freezeAt = secondsIntoRound }

    /// Seconds into the live part when the snapshot was taken (the end, unless skipped early), so the
    /// wandering green zone is judged where it was in the photo, not where it would have wandered to.
    private var freezeLive: Double {
        min(liveDuration, max(0, min(freezeAt, telegraphDuration + liveDuration) - telegraphDuration))
    }

    /// The middle of the green zone at time t of the live part.
    private func mid(_ t: Double) -> Double {
        min(0.95 - zoneHalf, max(0.2 + zoneHalf, zoneMid + zoneMove * sin(t * 1.3 + zonePhase)))
    }

    func tick(phase: RoundPhase, elapsed: Double, players: [Player]) {
        guard phase == .live else { return }
        let dt = max(0, min(0.2, elapsed - lastT))
        lastT = elapsed
        for p in players {
            guard var tank = tanks[p.id], let pose = p.pose else { continue }
            let l = pose[.leftWrist]?.y, rr = pose[.rightWrist]?.y
            var move: CGFloat = 0, n: CGFloat = 0
            if let l, let last = tank.lastL { move += abs(l - last); n += 1 }
            if let rr, let last = tank.lastR { move += abs(rr - last); n += 1 }
            tank.lastL = l
            tank.lastR = rr
            if n > 0 {
                // Hand movement in body heights; tiny jitters and tracking jumps don't count.
                let m = move / n / tank.h
                if m > 0.006 && m < 0.25 { tank.fuel += Double(m) * gain }
            }
            tank.fuel = max(0, min(1.12, tank.fuel - leak * dt))
            tanks[p.id] = tank
        }
    }

    func items(phase: RoundPhase, progress: Double) -> [DrawItem] {
        let t = phase == .live ? progress * liveDuration : (phase == .frozen ? freezeLive : 0)
        let m = mid(t)
        let gauge = !(phase == .live && blindFrom.map { t >= $0 } == true)
        return tanks.sorted(by: { $0.key < $1.key }).map { entry -> DrawItem in
            let id = entry.key, tank = entry.value
            var state = 0
            if phase == .frozen {
                state = tank.fuel >= m - zoneHalf && tank.fuel <= m + zoneHalf ? 1 : (tank.fuel > m + zoneHalf ? 2 : 0)
            }
            return .rocket(center: tank.spot, size: tank.side, fuel: tank.fuel, zoneLo: m - zoneHalf, zoneHi: m + zoneHalf,
                           color: id, gauge: gauge, state: state, sprite: sprite)
        }
    }

    func judge(poses: [Int: Pose], outlines: [Int: [CGPoint]], players: [Player], settings: GameSettings) -> [Int: RoundResult] {
        let m = mid(freezeLive), lo = m - zoneHalf, hi = m + zoneHalf
        var out: [Int: RoundResult] = [:]
        for p in players {
            guard let tank = tanks[p.id] else {
                out[p.id] = RoundResult.notSeen
                continue
            }
            var r = RoundResult()
            r.streakEligible = true
            let f = tank.fuel
            let miss = f < lo ? lo - f : (f > hi ? f - hi : 0)
            // In the zone 10; close 6 down to 3; any real pumping at least 1.
            if miss == 0 { r.delta = 10 }
            else if miss <= 0.04 { r.delta = 6 }
            else if miss <= 0.08 { r.delta = 5 }
            else if miss <= 0.12 { r.delta = 4 }
            else if miss <= 0.18 { r.delta = 3 }
            else { r.delta = f > 0.1 ? 1 : 0 }
            let words = miss == 0 ? "Fuel in the green: lift off" : (f > hi ? "Too much fuel" : (miss <= 0.18 ? "Nearly enough fuel" : "Not enough fuel"))
            r.lines = [ScoreLine(words, r.delta, art: sprite)]
            r.clean = miss == 0
            if let pose = poses[p.id] {
                let hands = [pose[.leftWrist], pose[.rightWrist]].compactMap { $0 }
                if r.clean { r.goodPoints = hands } else { r.hitPoints = hands }
            }
            r.note = miss == 0 ? "Lift off!" : (f > hi ? "Too much fuel!" : (miss <= 0.08 ? "Nearly there!" : "Not enough fuel!"))
            out[p.id] = r
        }
        return out
    }

    func banner(phase: RoundPhase) -> String {
        switch phase {
        case .telegraph: return "Fill your rocket to the green!"
        case .live:
            if let b = blindFrom, lastT >= b { return "NO PEEKING! STOP IN THE GREEN!" }
            return leak > 0 ? "PUMP! IT'S LEAKING!" : "PUMP YOUR ARMS!"
        case .frozen: return "LIFT OFF?"
        }
    }
}
