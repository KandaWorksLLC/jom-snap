import SwiftUI

enum ModeKind: String, CaseIterable, Identifiable {
    case boxDodge, holeInWall, statueTag, funnyFaces
    case laserGrid, mirrorMe, paintSplat, hotPotato, rubberBand
    case teamShape, rhythmDodge, bossBattle
    // New in 1.12 (Kelvin, 2026-12-11: "Add a few more full fledged camera based games").
    case superSave, popUpPals
    // 1.14, instead of Rocket Pump (Kelvin, 2026-12-30).
    case tugOfWar

    var id: String { rawValue }

    var title: String {
        switch self {
        case .boxDodge: return "Dodge & Grab"
        case .holeInWall: return "Hole in the Wall"
        case .statueTag: return "Statue Tag"
        case .funnyFaces: return "Funny Faces"
        case .laserGrid: return "Laser Grid"
        case .mirrorMe: return "Mirror Me"
        case .paintSplat: return "Paint Splat"
        case .hotPotato: return "Hot Potato"
        case .rubberBand: return "Rubber Band Jump"
        case .teamShape: return "Team Shape"
        case .rhythmDodge: return "Rhythm Dodge"
        case .bossBattle: return "Boss Battle"
        case .superSave: return "Super Save"
        case .popUpPals: return "Pop-Up Pals"
        case .tugOfWar: return "Tug of War"
        }
    }

    var howTo: String {
        switch self {
        case .boxDodge: return "Dodge the box buddies, grab the stars!"
        case .holeInWall: return "A wall is coming! Make your body fit the hole."
        case .statueTag: return "Dance while the watchers look away. FREEZE when one turns round!"
        case .funnyFaces: return "Copy the silly face before the snap!"
        case .laserGrid: return "Stay off the dotted lines. The lasers fire on SNAP!"
        case .mirrorMe: return "One player strikes a pose. Everyone else copies it!"
        case .paintSplat: return "Pop the blobs in your team's color. Stay away from the others!"
        case .hotPotato: return "The hot potato hops onto heads. Don't be under it when it blows!"
        case .rubberBand: return "Jump over the low band, duck under the high one!"
        case .teamShape: return "Work together to cover the shape with your bodies!"
        case .rhythmDodge: return "Crates slam down on the beat. Dodge every one!"
        case .bossBattle: return "Punch the boss's weak spots, then get out from under the storm clouds!"
        case .superSave: return "Block every ball with your hands. Don't touch the bombs!"
        case .popUpPals: return "Bop the pals when they pop up. Leave the spiky ones!"
        case .tugOfWar: return "Pull the rope to your side on every HEAVE! Crouch on DOWN!"
        }
    }

    /// The scoring rules, one line for the how-to-play card. Every game scores a round from 0 to 10 with one decimal
    /// (Kelvin, 2026-12-11: "Review all point systems and make sure they make sense"; 2027-01-01: "make perfect
    /// score 10 in all game modes and introduce decimals"), and a player's score for the game is the average of their
    /// rounds, so a perfect game is 10 too, games compare fairly in Party mode and stage stars mean the same
    /// everywhere.
    var scoring: String {
        switch self {
        case .boxDodge: return "Clean dodge +6 · Star +2 each · Bonks cost dodge points (head: all 6)"
        case .holeInWall: return "Up to 10 for fitting the hole · A perfect fit is 10"
        case .statueTag: return "Big dance moves up to 6 · Still at every freeze up to 4 · Moving while watched −1 for each watcher"
        case .funnyFaces: return "The right face 10 · Close up to 5"
        case .laserGrid: return "Untouched 10 · Zapped arm or leg −3, body −5, head: no points"
        case .mirrorMe: return "Up to 10 for a close copy · The leader gets the copiers' average"
        case .paintSplat: return "Your color +2 · Wrong color −1 · Black ink −2 · Up to 10"
        case .hotPotato: return "Safe at the boom +7 · Got out from under it +3"
        case .rubberBand: return "Cleared 8, up to 10 with room to spare · Nearly up to 3"
        case .teamShape: return "Team cover up to +6 · Your own coins up to +4"
        case .rhythmDodge: return "+1 per clean beat · No misses +2"
        case .bossBattle: return "Weak spot +2 (up to 3) · Dodged the lightning +4"
        case .superSave: return "Save +2 (5 shots) · Touched a bomb −2"
        case .popUpPals: return "Bop a pal +1 · Gold coin +3 · Spiky −2 · Up to 10"
        case .tugOfWar: return "On the beat up to 6 · Win the rope +2 · Low at SNAP! +2"
        }
    }

    /// Tile picture: a small night market scene for each game (tools/art/nightmarket).
    var art: String {
        switch self {
        case .boxDodge: return "TileDodge"
        case .holeInWall: return "TileWall"
        case .statueTag: return "TileStatue"
        case .funnyFaces: return "TileFaces"
        case .laserGrid: return "TileLaser"
        case .mirrorMe: return "TileMirror"
        case .paintSplat: return "TilePaint"
        case .hotPotato: return "TilePotato"
        case .rubberBand: return "TileBand"
        case .teamShape: return "TileTeam"
        case .rhythmDodge: return "TileRhythm"
        case .bossBattle: return "TileBoss"
        case .superSave: return "TileSave"
        case .popUpPals: return "TilePals"
        case .tugOfWar: return "TileTug"
        }
    }

    var symbol: String {
        switch self {
        case .boxDodge: return "star.fill"
        case .holeInWall: return "rectangle.portrait.inset.filled"
        case .statueTag: return "light.beacon.max.fill"
        case .funnyFaces: return "face.smiling.inverse"
        case .laserGrid: return "line.3.crossed.swirl.circle.fill"
        case .mirrorMe: return "figure.2.arms.open"
        case .paintSplat: return "paintpalette.fill"
        case .hotPotato: return "flame.fill"
        case .rubberBand: return "figure.jumprope"
        case .teamShape: return "person.3.fill"
        case .rhythmDodge: return "music.note"
        case .bossBattle: return "bolt.shield.fill"
        case .superSave: return "soccerball"
        case .popUpPals: return "hand.tap.fill"
        case .tugOfWar: return "flag.fill"
        }
    }

    var colors: [Color] {
        func c(_ r: Double, _ g: Double, _ b: Double) -> Color { Color(red: r, green: g, blue: b) }
        switch self {
        case .boxDodge: return [c(1.0, 0.36, 0.48), c(1.0, 0.6, 0.15)]
        case .holeInWall: return [c(0.95, 0.5, 0.3), c(0.7, 0.28, 0.2)]
        case .statueTag: return [c(0.1, 0.85, 0.75), c(0.2, 0.45, 1.0)]
        case .funnyFaces: return [c(1.0, 0.78, 0.1), c(0.75, 0.3, 1.0)]
        case .laserGrid: return [c(1.0, 0.2, 0.45), c(0.35, 0.1, 0.6)]
        case .mirrorMe: return [c(0.4, 0.8, 1.0), c(0.55, 0.35, 1.0)]
        case .paintSplat: return [c(1.0, 0.4, 0.75), c(0.2, 0.7, 1.0)]
        case .hotPotato: return [c(1.0, 0.65, 0.1), c(0.95, 0.25, 0.2)]
        case .rubberBand: return [c(0.5, 0.95, 0.3), c(0.1, 0.65, 0.5)]
        case .teamShape: return [c(0.3, 0.9, 0.85), c(0.2, 0.5, 0.95)]
        case .rhythmDodge: return [c(0.85, 0.35, 1.0), c(1.0, 0.35, 0.6)]
        case .bossBattle: return [c(0.45, 0.3, 0.85), c(0.15, 0.1, 0.35)]
        case .superSave: return [c(0.3, 0.88, 0.45), c(0.1, 0.5, 0.35)]
        case .popUpPals: return [c(1.0, 0.72, 0.2), c(0.55, 0.82, 0.25)]
        case .tugOfWar: return [c(0.35, 0.62, 1.0), c(0.92, 0.3, 0.45)]
        }
    }

    /// Shown with a NEW! badge on the game picker.
    var isNew: Bool { [.superSave, .popUpPals, .tugOfWar].contains(self) }

    /// Fewest players the mode needs to be fun. Below this it still runs, with a computer stand-in where needed.
    var minPlayers: Int {
        switch self {
        case .mirrorMe, .paintSplat: return 2
        default: return 1
        }
    }

    /// Boss Battle's snap is a thunder strike: "Ohhhhh SNAP!" with lightning, instead of "Joooom SNAP!" and the
    /// camera shutter (Kelvin, 2026-12-11).
    var thunderSnap: Bool { self == .bossBattle }

    func make() -> GameMode {
        switch self {
        case .boxDodge: return BoxDodgeMode()
        case .holeInWall: return HoleInWallMode()
        case .statueTag: return StatueTagMode()
        case .funnyFaces: return FunnyFacesMode()
        case .laserGrid: return LaserGridMode()
        case .mirrorMe: return MirrorMeMode()
        case .paintSplat: return PaintSplatMode()
        case .hotPotato: return HotPotatoMode()
        case .rubberBand: return RubberBandMode()
        case .teamShape: return TeamShapeMode()
        case .rhythmDodge: return RhythmDodgeMode()
        case .bossBattle: return BossBattleMode()
        case .superSave: return SuperSaveMode()
        case .popUpPals: return PopUpPalsMode()
        case .tugOfWar: return TugOfWarMode()
        }
    }
}

/// One tile on the game menu.
enum MenuTile: Hashable {
    case mode(ModeKind)
    case party
}

/// The game picker in pages: 5 big tiles in a row on a wide screen, three rows of 2 upright. The left and right
/// arrows move between pages and wrap around.
enum MenuPages {
    /// Rhythm Dodge is gone from the pickers (Kelvin, 2026-12-30: happy to remove it).
    static let all: [MenuTile] = [.party, .mode(.boxDodge), .mode(.tugOfWar), .mode(.statueTag), .mode(.holeInWall),
                                  .mode(.laserGrid), .mode(.bossBattle), .mode(.superSave), .mode(.popUpPals), .mode(.hotPotato),
                                  .mode(.rubberBand), .mode(.mirrorMe), .mode(.teamShape), .mode(.paintSplat), .mode(.funnyFaces)]

    static func perPage(portrait: Bool) -> Int { portrait ? 6 : 5 }

    static func pageCount(_ total: Int, portrait: Bool) -> Int {
        max(1, (total + perPage(portrait: portrait) - 1) / perPage(portrait: portrait))
    }

    /// The indexes (into a list of `total` items) shown on one page.
    static func range(_ page: Int, total: Int, portrait: Bool) -> Range<Int> {
        let n = perPage(portrait: portrait)
        let p = max(0, min(pageCount(total, portrait: portrait) - 1, page))
        return (p * n)..<min(total, p * n + n)
    }

    static func tiles(_ page: Int, portrait: Bool) -> [MenuTile] {
        Array(all[range(page, total: all.count, portrait: portrait)])
    }
}

/// Where the picker's tiles and arrows sit, in normalized screen coordinates (0...1 of the screen the players watch):
/// one row of big tiles along the bottom, two columns when upright. The chosen game's own scene fills the rest. Tiles
/// touch each other here, so a hand between two of them is always on one; they are drawn with a gap.
enum MenuLayout {
    static func rect(_ i: Int, count: Int, portrait: Bool = false) -> CGRect {
        let cols = portrait ? 2 : 5
        let left: CGFloat = portrait ? 0.15 : 0.092, right: CGFloat = 1 - left
        let top: CGFloat = portrait ? 0.5 : 0.62, h: CGFloat = portrait ? 0.15 : 0.36
        let w = (right - left) / CGFloat(cols)
        // A short last row stays centered.
        let row = i / cols, col = i % cols
        let inRow = max(1, min(cols, count - row * cols))
        let shift = CGFloat(cols - inRow) * w / 2
        return CGRect(x: left + shift + CGFloat(col) * w, y: top + CGFloat(row) * h, width: w, height: h)
    }

    static func tileIndex(at p: CGPoint, count: Int, portrait: Bool = false) -> Int? {
        (0..<count).first { rect($0, count: count, portrait: portrait).contains(p) }
    }

    /// The left (-1) or right (1) arrow, level with the tiles. A bit larger than it looks, so it's easy to hit.
    static func arrowRect(_ d: Int, portrait: Bool = false) -> CGRect {
        let w: CGFloat = portrait ? 0.15 : 0.092, h: CGFloat = portrait ? 0.2 : 0.36
        let cy: CGFloat = portrait ? 0.725 : 0.8
        return CGRect(x: d < 0 ? 0 : 1 - w, y: cy - h / 2, width: w, height: h)
    }
}

/// Where "Let's play!" sits on "Who's playing?": bottom right, where the next button always is.
enum IdentifyLayout {
    static func goRect(portrait: Bool = false) -> CGRect {
        portrait ? CGRect(x: 0.2, y: 0.86, width: 0.6, height: 0.11)
                 : CGRect(x: 0.73, y: 0.79, width: 0.26, height: 0.2)
    }
}

/// Where the winner screen's choices sit: one row of buttons along the bottom, two columns when upright.
enum ResultsLayout {
    static func rect(_ i: Int, count: Int, portrait: Bool = false) -> CGRect {
        let cols = portrait ? 2 : max(1, count)
        let w: CGFloat = portrait ? 0.46 : min(0.27, 0.96 / CGFloat(cols))
        let h: CGFloat = portrait ? 0.085 : 0.18
        let rows = (count + cols - 1) / cols
        let row = i / cols, col = i % cols
        let inRow = max(1, min(cols, count - row * cols))
        return CGRect(x: 0.5 - CGFloat(inRow) * w / 2 + CGFloat(col) * w, y: 0.985 - CGFloat(rows - row) * h, width: w, height: h)
    }

    static func tileIndex(at p: CGPoint, count: Int, portrait: Bool = false) -> Int? {
        (0..<count).first { rect($0, count: count, portrait: portrait).contains(p) }
    }
}

enum RoundPhase {
    case telegraph, live, frozen
}

struct RoundContext {
    let round: Int
    let roundsInMode: Int
    let players: [Player]
    let settings: GameSettings
    /// The stage being played, 0 to 9 (see Stages.swift): every game gets harder stage by stage.
    var level: Int = 0
    /// Width / height of the camera image: about 1.78 in landscape, 0.56 in portrait.
    var aspect: CGFloat = 16.0 / 9.0

    /// Dodge & Grab's own stage settings.
    var stage: BoxStage { BoxStage(rawValue: max(0, min(9, level))) ?? .jellyPark }
    /// 0 on the first stage, 1 on the last.
    var hardness: CGFloat { CGFloat(max(0, min(9, level))) / 9 }

    var poses: [Pose] { players.compactMap(\.pose) }

    /// Tabletop or small-room play: only head, torso and arms are scored.
    var upperBody: Bool { settings.upperBodyOnly || settings.tabletop }

    /// Size correction for shapes designed on a 16:9 landscape frame, so they keep their on-screen size
    /// in portrait. Multiply normalized widths by `wf` and heights by `hf`.
    var wf: CGFloat { sqrt((16.0 / 9.0) / max(0.2, aspect)) }
    var hf: CGFloat { sqrt(max(0.2, aspect) / (16.0 / 9.0)) }

    /// Rough body size in camera-height units (shoulder width × 4.2), for sizing shapes to the players.
    var unit: CGFloat {
        let ws = poses.compactMap { p -> CGFloat? in
            guard let l = p[.leftShoulder], let r = p[.rightShoulder] else { return nil }
            return hypot((l.x - r.x) * aspect, l.y - r.y)
        }
        let fallback: CGFloat = (settings.tabletop ? 0.9 : 0.6) * hf
        guard !ws.isEmpty else { return fallback }
        return clamp(ws.reduce(0, +) / CGFloat(ws.count) * 4.2, 0.25, 1.6)
    }

    /// Converts a horizontal distance in camera-height units to a normalized x distance.
    func dx(_ hu: CGFloat) -> CGFloat { hu / max(0.2, aspect) }

    var avgHeight: CGFloat {
        let hs = poses.map(\.height)
        return hs.isEmpty ? 0.7 : hs.reduce(0, +) / CGFloat(hs.count)
    }

    var avgHeadY: CGFloat {
        let ys = poses.compactMap { $0.head?.y }
        return ys.isEmpty ? 0.25 : ys.reduce(0, +) / CGFloat(ys.count)
    }

    var avgFootY: CGFloat {
        let ys = poses.compactMap(\.footY)
        return ys.isEmpty ? min(0.97, avgHeadY + avgHeight * 0.88) : ys.reduce(0, +) / CGFloat(ys.count)
    }

    var avgKneeY: CGFloat {
        let ys = poses.flatMap { [$0[.leftKnee]?.y, $0[.rightKnee]?.y].compactMap { $0 } }
        return ys.isEmpty ? avgFootY - avgHeight * 0.24 : ys.reduce(0, +) / CGFloat(ys.count)
    }
}

protocol GameMode: AnyObject {
    var kind: ModeKind { get }
    var telegraphDuration: Double { get }
    var liveDuration: Double { get }
    var needsOutlines: Bool { get }
    var needsFaces: Bool { get }
    func setFaces(_ faces: [Int: VisionJobs.FaceReading])
    func startRound(_ ctx: RoundContext)
    func tick(phase: RoundPhase, elapsed: Double, players: [Player])
    func items(phase: RoundPhase, progress: Double) -> [DrawItem]
    func judge(poses: [Int: Pose], outlines: [Int: [CGPoint]], players: [Player], settings: GameSettings) -> [Int: RoundResult]
    func banner(phase: RoundPhase) -> String
    /// Keep the middle of the screen clear while playing (see GameScreenView.quietLive).
    var quietLiveHUD: Bool { get }
    /// Seconds into the live part when "Joooom" starts stretching towards SNAP! (0: from the start). Statue Tag
    /// starts it at its last freeze.
    var jomFrom: Double { get }
    /// Statue Tag: true while a watcher is looking (freeze!), false while players dance; nil in other games.
    var freezing: Bool? { get }
    /// Points each player has won so far this round, for games that score as they go (shown over their heads).
    var tally: [Int: Points] { get }
}

extension GameMode {
    var quietLiveHUD: Bool { false }
    var jomFrom: Double { 0 }
    var freezing: Bool? { nil }
    var tally: [Int: Points] { [:] }
    var needsOutlines: Bool { false }
    var needsFaces: Bool { false }
    func setFaces(_ faces: [Int: VisionJobs.FaceReading]) {}
    func tick(phase: RoundPhase, elapsed: Double, players: [Player]) {}
}

func clamp(_ v: CGFloat, _ lo: CGFloat, _ hi: CGFloat) -> CGFloat { min(hi, max(lo, v)) }


// MARK: - Dodge & Grab stages

/// What flies at the players in each of Dodge & Grab's worlds: the night market's own pests.
enum BoxTheme: String, CaseIterable {
    case fruit, spice, toys, storm, ghosts

    var sprites: [String] {
        switch self {
        case .fruit: return ["Durian", "Rambutan", "DurianRed", "Mangosteen"]
        case .spice: return ["Chili", "Pineapple", "Coconut", "ChiliGreen"]
        case .toys: return ["Firecracker", "Gasing", "Drum", "Bomb"]
        case .storm: return ["StormCloud", "Meteor", "Crab", "IceBall"]
        case .ghosts: return ["GhostPurple", "Ghost", "GhostGreen", "DurianRed"]
        }
    }

    func sprite(_ variant: Int) -> String { sprites[abs(variant) % sprites.count] }
}

struct BoxLook {
    let theme: BoxTheme
    let variant: Int
    var sprite: String { theme.sprite(variant) }
}

enum BoxStage: Int, CaseIterable, Identifiable {
    case jellyPark, bubbleGarden, fruitStall, nightMarket, giftFactory, toyTown, robotLab, spaceStation, monsterIsland, thunderCastle

    var id: Int { rawValue }
    var number: Int { rawValue + 1 }

    var theme: BoxTheme { [BoxTheme.fruit, .spice, .toys, .storm, .ghosts][rawValue / 2] }

    /// Box buddies on screen in a round (0-based). Never fewer than 3 (Kelvin, 2026-12-10).
    func boxCount(round r: Int) -> Int {
        let base = [3, 3, 3, 3, 4, 4, 4, 4, 5, 5][rawValue]
        let cap = [4, 4, 5, 5, 5, 6, 6, 6, 7, 7][rawValue]
        return min(base + r / 2, cap)
    }

    /// How many of a round's boxes move; the rest sit still. About a third sit still (at least one), except
    /// for a gentle start with a single mover in the first two rounds of the first three stages.
    func movingCount(round r: Int, of total: Int) -> Int {
        if r < 2 && rawValue < 3 { return 1 }
        return max(1, total - max(1, (total + 1) / 3))
    }

    var speed: ClosedRange<CGFloat> {
        let lo = 0.06 + CGFloat(rawValue) * 0.01
        return lo...(lo + 0.04)
    }

    /// From stage 5, boxes can fly diagonally from the first round.
    var diagonal: Bool { rawValue >= 4 }
    /// The round from which moving boxes change direction mid-round (0-based): round 5, or round 4 from stage 7.
    var turnsFromRound: Int { rawValue >= 6 ? 3 : 4 }
    /// From stage 6, stars drift too.
    var driftingStars: Bool { rawValue >= 5 }
    /// How far from the body stars sit, in body heights: further out on later stages.
    var starReach: ClosedRange<CGFloat> {
        let lo = 0.22 + CGFloat(rawValue) * 0.012
        return lo...(lo + 0.16)
    }
}

// MARK: - Dodge & Grab

final class BoxDodgeMode: GameMode {
    let kind = ModeKind.boxDodge
    private(set) var telegraphDuration = 2.6
    private(set) var liveDuration = 4.0
    var needsOutlines: Bool { true }
    var quietLiveHUD: Bool { true }
    private(set) var stage: BoxStage = .jellyPark

    /// Two stars to grab every round, +2 each, on top of 6 for a clean dodge: 10 at most, like every game.
    static let starsPerRound = 2

    /// A box buddy. Still ones have no legs and keep their spot all round. Moving ones bounce around the play
    /// area; each leg is a velocity that starts at `at` seconds into the round, so in later rounds a box can
    /// turn or reverse mid-round. Positions are a pure function of time, so the snapshot judges exactly what
    /// was drawn.
    private struct MovingBox { var origin: CGRect; var legs: [Leg]; var look: BoxLook }
    private struct Leg { var at: Double; var vx: CGFloat; var vy: CGFloat }
    private enum Path: CaseIterable { case across, upDown, diagonal }
    private struct Goodie { var origin: CGPoint; var radius: CGFloat; var vx: CGFloat; var phase: Double }
    private var boxes: [MovingBox] = []
    private var goodies: [Goodie] = []
    private var collected = Set<Int>()
    private var xRange: ClosedRange<CGFloat> = 0.03...0.97
    private var yRange: ClosedRange<CGFloat> = 0.1...0.95
    private var tabletop = false
    private var aspect: CGFloat = 16.0 / 9.0
    /// This round's moving boxes change direction mid-round.
    private var turns = false

    func startRound(_ ctx: RoundContext) {
        stage = ctx.stage
        aspect = ctx.aspect
        collected = []
        let r = ctx.round
        telegraphDuration = max(2.0, 2.8 - Double(r) * 0.08) + ctx.settings.tvDelay
        liveDuration = max(3.2, 4.2 - Double(r) * 0.1)
        let headY = ctx.avgHeadY, footY = ctx.avgFootY, h = ctx.avgHeight
        // Tabletop: players sit close, so only heads and shoulders show. Bigger, slower buddies
        // stay around head height, and stars float within a head-dodge's reach.
        let table = ctx.settings.tabletop
        tabletop = table
        let top: CGFloat, bottom: CGFloat
        let wf = ctx.wf, hf = ctx.hf
        if table {
            top = clamp(headY - 0.3 * hf, 0.03, 0.4)
            bottom = clamp(headY + 0.38 * hf, top + 0.4 * hf, 0.98)
        } else {
            top = clamp(headY - h * 0.1, 0.04, 0.6)
            bottom = clamp(ctx.settings.upperBodyOnly ? headY + h * 0.55 : footY + 0.02, top + 0.25, 0.98)
        }
        xRange = 0.03...0.97
        yRange = top...bottom
        // Smaller boxes than before (Kelvin, 2026-12-10); tabletop players sit close, so a bit bigger there.
        // Square in camera-height units, so the buddy art fills its box and a bonk is a touch on the picture.
        let grow: CGFloat = table ? 1.3 : 1
        let total = min(stage.boxCount(round: r), table ? 5 : 7)
        let moving = stage.movingCount(round: r, of: total)
        turns = r >= stage.turnsFromRound
        // Faster every round, on top of each stage's own speed.
        let speedUp = (1 + CGFloat(r) * 0.1) * (table ? 0.8 : 1)
        // Directions open up as the match goes on: side to side first, then up and down and diagonal,
        // then turns mid-round.
        let paths: [Path] = r < 2 ? (stage.diagonal ? [.across, .diagonal] : [.across]) : Path.allCases
        let ps = ctx.poses
        var placed: [CGRect] = []
        boxes = []
        for i in 0..<total {
            let side = CGFloat.random(in: 0.11...0.145) * grow * hf
            let w = side / max(0.2, aspect), hh = side
            let still = i >= moving
            let maxX = 0.97 - w, maxY = max(top, bottom - hh)
            var rect = CGRect(x: 0.5, y: top, width: w, height: hh)
            for _ in 0..<12 {
                if still, (i - moving) % 2 == 0, !ps.isEmpty {
                    // Every other still box sits on someone's spot, at head or chest height and a little to one
                    // side, so they have to lean, duck or step away.
                    let pose = ps[(i + Int.random(in: 0..<ps.count)) % ps.count]
                    let y = (Bool.random() ? pose.head?.y : pose.shoulderMid?.y) ?? pose.center.y
                    let x = pose.center.x + CGFloat.random(in: -0.8...0.8) * w
                    rect.origin = CGPoint(x: clamp(x - w / 2, 0.03, maxX), y: clamp(y - hh / 2, top, maxY))
                } else {
                    rect.origin = CGPoint(x: CGFloat.random(in: 0.03...maxX), y: CGFloat.random(in: top...maxY))
                }
                if !placed.contains(where: { $0.insetBy(dx: -0.04, dy: -0.04).intersects(rect) }) { break }
            }
            placed.append(rect)
            var legs: [Leg] = []
            if !still {
                // The first mover always shows the newest direction, so each step up is easy to spot.
                let path = i == 0 && r >= 2 ? [Path.upDown, .diagonal].randomElement()! : paths.randomElement()!
                let v = CGFloat.random(in: stage.speed) * speedUp
                let sx: CGFloat = Bool.random() ? 1 : -1, sy: CGFloat = Bool.random() ? 1 : -1
                switch path {
                case .across: legs = [Leg(at: 0, vx: v * sx, vy: 0)]
                case .upDown: legs = [Leg(at: 0, vx: 0, vy: v * 0.75 * sy)]
                case .diagonal: legs = [Leg(at: 0, vx: v * 0.8 * sx, vy: v * 0.6 * sy)]
                }
                if turns {
                    // One surprise turn during the live part, two from round 6 or stage 8.
                    var at = telegraphDuration + liveDuration * Double.random(in: 0.2...0.4)
                    for _ in 0..<(r >= 5 || stage.rawValue >= 7 ? 2 : 1) {
                        guard let last = legs.last else { break }
                        legs.append(turn(last, at: at))
                        at += liveDuration * Double.random(in: 0.3...0.4)
                    }
                }
            }
            boxes.append(MovingBox(origin: rect, legs: legs, look: BoxLook(theme: stage.theme, variant: i + Int.random(in: 0..<8))))
        }

        // Two stars to grab every round, placed where players can reach them: further out on later stages.
        goodies = []
        for i in 0..<Self.starsPerRound {
            let anchor = ps.isEmpty ? nil : ps[i % ps.count]
            let ph = table ? 0.55 * hf : (anchor?.height ?? h)
            let cx = (table ? anchor?.head?.x : nil) ?? anchor?.center.x ?? CGFloat.random(in: 0.2...0.8)
            let cy = table ? clamp((anchor?.head?.y ?? headY) + 0.1, top + 0.1, bottom - 0.1) : (anchor?.center.y ?? (top + bottom) / 2)
            var c = CGPoint.zero
            for _ in 0..<10 {
                let a = CGFloat.random(in: 0...(2 * .pi))
                let d = ph * CGFloat.random(in: stage.starReach)
                c = CGPoint(x: clamp(cx + cos(a) * d * wf * wf, 0.06, 0.94), y: clamp(cy - abs(sin(a)) * d * 1.1, top + 0.03, bottom - 0.05))
                if !placed.contains(where: { $0.insetBy(dx: -0.04, dy: -0.04).contains(c) }) { break }
            }
            let drift = stage.driftingStars ? CGFloat.random(in: 0.015...0.03) * (Bool.random() ? 1 : -1) : 0
            goodies.append(Goodie(origin: c, radius: max(0.04, ph * 0.075), vx: drift, phase: Double.random(in: 0...6)))
        }
    }

    /// Bounces a coordinate back and forth inside lo...hi.
    private func reflect(_ v: CGFloat, _ lo: CGFloat, _ hi: CGFloat) -> CGFloat {
        let span = hi - lo
        guard span > 0 else { return lo }
        var m = (v - lo).truncatingRemainder(dividingBy: 2 * span)
        if m < 0 { m += 2 * span }
        return lo + (m <= span ? m : 2 * span - m)
    }

    /// A mid-round change of direction: straight back the way it came, or off at a new angle, sometimes with
    /// a burst of speed.
    private func turn(_ leg: Leg, at: Double) -> Leg {
        let speed = hypot(leg.vx, leg.vy)
        guard speed > 0 else { return Leg(at: at, vx: 0, vy: 0) }
        let ux = leg.vx / speed, uy = leg.vy / speed
        let angle: CGFloat = Bool.random() ? .pi : CGFloat.random(in: 0.35...0.65) * .pi * (Bool.random() ? 1 : -1)
        let v = speed * (Bool.random() ? 1.3 : 1)
        return Leg(at: at, vx: (ux * cos(angle) - uy * sin(angle)) * v, vy: (ux * sin(angle) + uy * cos(angle)) * v)
    }

    private func rect(_ b: MovingBox, t: Double) -> CGRect {
        let w = b.origin.width, h = b.origin.height
        // Distance travelled so far, leg by leg; bouncing off the edges is folded in by `reflect`.
        var dx: CGFloat = 0, dy: CGFloat = 0
        for (i, leg) in b.legs.enumerated() where leg.at < t {
            let end = i + 1 < b.legs.count ? min(t, b.legs[i + 1].at) : t
            dx += leg.vx * CGFloat(end - leg.at)
            dy += leg.vy * CGFloat(end - leg.at)
        }
        let x = reflect(b.origin.minX + dx, xRange.lowerBound, xRange.upperBound - w)
        let y = reflect(b.origin.minY + dy, yRange.lowerBound, max(yRange.lowerBound, yRange.upperBound - h))
        return CGRect(x: x, y: y, width: w, height: h)
    }

    private func center(_ g: Goodie, t: Double) -> CGPoint {
        CGPoint(x: reflect(g.origin.x + g.vx * CGFloat(t), 0.06, 0.94),
                y: g.origin.y + CGFloat(sin(t * 2.2 + g.phase)) * 0.012)
    }

    private var endTime: Double { telegraphDuration + liveDuration }

    func items(phase: RoundPhase, progress: Double) -> [DrawItem] {
        let t: Double
        switch phase {
        case .telegraph: t = progress * telegraphDuration
        case .live: t = telegraphDuration + progress * liveDuration
        case .frozen: t = endTime
        }
        let solid = phase != .telegraph
        let alpha = phase == .telegraph ? 0.35 + 0.65 * progress : 1
        var out: [DrawItem] = boxes.map { .box(rect($0, t: t), solid: solid, alpha: alpha, look: $0.look) }
        for (i, g) in goodies.enumerated() {
            out.append(.goodie(center: center(g, t: t), radius: g.radius, solid: solid, collected: collected.contains(i)))
        }
        return out
    }

    func judge(poses: [Int: Pose], outlines: [Int: [CGPoint]], players: [Player], settings: GameSettings) -> [Int: RoundResult] {
        // The art doesn't reach the very corners of its box, so the corners don't bonk.
        let finals = boxes.map { b -> CGRect in
            let r = rect(b, t: endTime)
            return r.insetBy(dx: r.width * 0.08, dy: r.height * 0.08)
        }
        let stars = goodies.map { (center($0, t: endTime), $0.radius) }
        let parts = BodyPart.scored(upperBodyOnly: settings.upperBodyOnly || tabletop)
        var out: [Int: RoundResult] = [:]
        for p in players {
            guard let pose = poses[p.id] else {
                out[p.id] = RoundResult.notSeen
                continue
            }
            // Each body part touched, and the buddy that touched it (for the points screen).
            var by: [BodyPart: Int] = [:]
            for part in parts {
                let pts = part.joints.compactMap { pose[$0] }
                if let k = finals.indices.first(where: { b in pts.contains { finals[b].contains($0) } }) { by[part] = k }
            }
            // Outline check: a box holding 15%+ of the player's outline catches the nearest body part.
            let outline = outlines[p.id] ?? []
            if outline.count > 20 {
                for (k, box) in finals.enumerated() {
                    let inside = outline.filter { box.contains($0) }.count
                    if Double(inside) / Double(outline.count) >= 0.15 {
                        let candidates = parts.filter { by[$0] == nil }.compactMap { part -> (BodyPart, CGFloat)? in
                            let ds = part.joints.compactMap { pose[$0] }.map { dist($0, box) }
                            guard let d = ds.min() else { return nil }
                            return (part, d)
                        }
                        if let nearest = candidates.min(by: { $0.1 < $1.1 }), nearest.1 < pose.height * 0.12 {
                            by[nearest.0] = k
                        }
                    }
                }
            }
            let hit = Set(by.keys)

            var r = RoundResult()
            r.streakEligible = true
            for part in hit { r.hitPoints += part.joints.compactMap { pose[$0] } }

            // Stars: any body part touching counts (joints or the body outline).
            var grabbed = 0
            for (i, s) in stars.enumerated() {
                let reach = s.1 * 1.3
                let touchJoint = pose.points.values.first { hypot($0.x - s.0.x, $0.y - s.0.y) <= reach }
                let touchOutline = outline.contains { hypot($0.x - s.0.x, $0.y - s.0.y) <= s.1 }
                if touchJoint != nil || touchOutline {
                    grabbed += 1
                    collected.insert(i)
                    r.goodPoints.append(touchJoint ?? s.0)
                }
            }

            r.delta = Judge.dodgePoints(hit, outOf: 6) + Points(grabbed * 2)
            r.lines = Judge.dodgeLines(by.mapValues { k in
                let art = boxes[k].look.sprite
                return Judge.Toucher(name: ArtName.of(art), verb: "bonked", art: art)
            }, outOf: 6)
            if grabbed > 0 { r.lines.append(ScoreLine(Judge.count(grabbed, "Star"), Points(grabbed * 2), art: "Star")) }
            r.clean = hit.isEmpty
            if hit.isEmpty {
                r.note = grabbed == Self.starsPerRound ? "Clean, with both stars!" : (grabbed > 0 ? "Star grabbed! Clean!" : "Clean!")
            } else {
                r.note = grabbed > 0 ? "Star, but bonked!" : (hit.contains(.head) ? "Bonk on the head!" : "Bonked by a buddy!")
            }
            out[p.id] = r
        }
        return out
    }

    private func dist(_ p: CGPoint, _ r: CGRect) -> CGFloat {
        let dx = max(r.minX - p.x, 0, p.x - r.maxX)
        let dy = max(r.minY - p.y, 0, p.y - r.maxY)
        return hypot(dx, dy)
    }

    func banner(phase: RoundPhase) -> String {
        switch phase {
        case .telegraph: return turns ? "Careful, they turn!" : "Spot the stars..."
        case .live: return "DODGE & GRAB!"
        case .frozen: return "SNAP!"
        }
    }
}

// MARK: - Statue Tag

/// Statue Tag's watcher, one per world: an animal seen from behind while it's green (dance!) and from the front when it
/// turns round (freeze!).
enum StatueWatcher: Int, CaseIterable {
    case tiger, tapir, orangutan, hornbill, sunBear

    private var name: String { ["Tiger", "Tapir", "Orangutan", "Hornbill", "SunBear"][rawValue] }
    var front: String { "Watch\(name)" }
    var back: String { "Watch\(name)Back" }
}

final class StatueTagMode: GameMode {
    let kind = ModeKind.statueTag
    private(set) var telegraphDuration = 1.6
    private(set) var liveDuration = 10.0

    // Statue Tag as Kelvin asked for it (2026-12-11): points live while dancing (more for harder moves), minus points
    // live for every move while a watcher looks (each looking watcher takes one), the watchers turn slowly instead of
    // a timer, more watchers and less predictable turns stage by stage, and short freezes, so it's more dancing than
    // freezing.
    // Kelvin after playing 1.15 (2027-01-01): "Dance and freeze is still too easy. Make freeze check a lot more
    // strict ... This game is currently dance to max points and almost never minus points". The freeze check used to
    // average every joint's movement, so a whole arm could wave while the rest stood still; it now catches any part of
    // the body that moves a few centimetres (`movedParts`), judged on the middle of the last few camera frames so
    // Vision's wobble can't. Dancing earns at most 6 of a round's 10 points, and only with big moves all the way
    // through; the other 4 are for the statues, a share for every freeze held perfectly still.

    /// Dance points top out at 6 and the statues earn the other 4, so a perfect round is 10.
    static let danceMax: Points = 6
    static let statueMax: Points = 4
    /// Dancing full marks: moves worth this much on average (a groove is 1, arms up or a big move 2, a jump, a
    /// squat or both hands up 3), one a second, all round.
    private static let topDance = 2.5
    /// Checks a statue needs, after the one that took its pose, to earn a freeze's points: proof they were seen
    /// standing there, not a count of frames. A slow or hot phone (and the simulator) checks only a few frames in a
    /// short look, and a player who stood perfectly still lost the points for it; a real move is still caught.
    private static let seenStill = 1

    /// One turn of one watcher: it turns round over `turn` seconds (stopping partway for `pause` seconds on the
    /// sneaky ones), looks for `hold` seconds, then turns back over `back` seconds. A fake turn (`depth` < 1)
    /// stops partway and turns back without looking.
    private struct Turn {
        var start: Double
        var turn: Double
        var pause: Double = 0
        var hold: Double
        var back: Double = 0.5
        var depth: Double = 1
    }

    private var watchers: [StatueWatcher] = [.tiger]
    /// Each watcher's turns this round. The last turn, all of them together, lasts until the snap.
    private var turns: [[Turn]] = []
    private var finalStart: Double = 7
    private var grace = 0.35
    /// How far each part of the body may move while frozen, as a share of the stage 1 limits (see `stillParts`).
    private var strictness: CGFloat = 1
    private var upper = false
    private var aspect: CGFloat = 16.0 / 9.0
    /// From stage 7 the statues hold a pose at the last freeze: the pose, and its card.
    private var statuePose: PoseTemplate?
    private var card: [Joint: CGPoint] = [:]
    private var lastPoseName: String?
    /// How many dance moves someone dancing non-stop gets this round, and each freeze's share of the statue points.
    private var danceBeats = 8
    private var shares: [Points] = []

    /// Round points so far (0...10), and what dancing, the statues and getting caught added up to, by player slot.
    private var points: [Int: Points] = [:]
    private var danceValue: [Int: Int] = [:]
    private var danceWon: [Int: Points] = [:]
    private var moves: [Int: Int] = [:]
    private var statueWon: [Int: Points] = [:]
    private var statuesHeld: [Int: Int] = [:]
    private var caughtLost: [Int: Points] = [:]
    private var caughtTimes: [Int: Int] = [:]
    private var finalMovers: [Int: [CGPoint]] = [:]
    /// Recent poses (for dance moves), each player's last few camera frames (for the freeze check), the statue a
    /// frozen player must hold, and the hips' usual height.
    private var history: [Int: [(t: Double, pose: Pose)]] = [:]
    private var frames: [Int: [Pose]] = [:]
    /// When each player's last camera frame was taken in.
    private var freshAt: [Int: Double] = [:]
    /// New camera frames and the time players were in view this round, for the game's log: the freeze check
    /// loosens below about 15 frames a second (see docs/HANDOFF.md), and a playtest log shows what the phone managed.
    private var freshCount = 0
    private var inView = 0.0
    private var lastTick: Double?
    private var stage = 0
    private var lastAward: [Int: Double] = [:]
    private var still: [Int: (points: [Joint: CGPoint], height: CGFloat)] = [:]
    private var over: [Int: Int] = [:]
    private var lastCaught: [Int: Double] = [:]
    private var level: [Int: (y: CGFloat, t: Double)] = [:]
    private var heads: [Int: CGPoint] = [:]
    private var pops: [(id: Int, text: String, good: Bool, at: Double)] = []
    private var seen: Set<Int> = []
    /// True from the moment a watcher looks until they have all turned away again (the music stops meanwhile).
    private var frozenNow = false
    private var lookStart: Double = 0
    private var wasTurning = false
    /// Freezes so far this round, and who was checked and who was caught in the one going on.
    private var freezes = 0
    private var checked: [Int: Int] = [:]
    private var caughtNow: Set<Int> = []
    /// How much each player's joints wobble in the camera while they stand still (the last 40 frames' jitter, in
    /// body heights), kept for the whole match: the freeze check never catches a move smaller than a clear step
    /// above it. A small child far from the camera wobbles more than an adult close by.
    private var wobble: [Int: [Joint: [CGFloat]]] = [:]

    var jomFrom: Double { finalStart }
    var freezing: Bool? { frozenNow }
    var tally: [Int: Points] { points }

    func startRound(_ ctx: RoundContext) {
        let i = ctx.level
        stage = i
        upper = ctx.upperBody
        aspect = ctx.aspect
        // One watcher on stages 1 to 3, two on 4 to 7, three from stage 8; the world's own watcher comes first.
        let n = i <= 2 ? 1 : (i <= 6 ? 2 : 3)
        let first = StatueWatcher(rawValue: i / 2) ?? .tiger
        watchers = (0..<n).map { StatueWatcher(rawValue: (first.rawValue + $0 * 2) % StatueWatcher.allCases.count) ?? .tiger }
        telegraphDuration = 1.6 + ctx.settings.tvDelay
        let looks = plan(level: i, watchers: n)
        danceBeats = countBeats()
        // A share of the statue points for every freeze, the last one included.
        shares = Judge.spread(Self.statueMax, weights: Array(repeating: 1, count: looks + 1))
        // A moment to come to a stop once a watcher looks, shorter stage by stage (the statue is then the middle of
        // the next few frames). Players see the TV a moment late, so a frozen player has a moment more there.
        grace = max(0.3, 0.55 - 0.025 * Double(i)) + ctx.seenDelay
        // Stricter stage by stage: on stage 10 a little over three quarters of stage 1's limits.
        strictness = 1 - 0.025 * CGFloat(i)
        if i >= 6 {
            let pose = PoseTemplate.pick(upperBody: upper, level: i >= 7 ? 6 : 2, avoid: lastPoseName)
            statuePose = pose
            lastPoseName = pose.name
            card = PoseMatch.fit(pose.points)
        } else {
            statuePose = nil
            card = [:]
        }
        points = [:]
        danceValue = [:]
        danceWon = [:]
        moves = [:]
        statueWon = [:]
        statuesHeld = [:]
        caughtLost = [:]
        caughtTimes = [:]
        finalMovers = [:]
        history = [:]
        frames = [:]
        freshAt = [:]
        freshCount = 0
        inView = 0
        lastTick = nil
        lastAward = [:]
        still = [:]
        over = [:]
        lastCaught = [:]
        level = [:]
        heads = [:]
        pops = []
        seen = []
        frozenNow = false
        wasTurning = false
        freezes = 0
        checked = [:]
        caughtNow = []
    }

    /// The round's turns. Slow, regular turns on stage 1; then quicker turns, surprise timing, fake turns that stop
    /// halfway, and sneaky pauses mid-turn, stage by stage. The freezes stay short (about a second). Returns how many
    /// times the watchers really look before the last freeze.
    private func plan(level i: Int, watchers n: Int) -> Int {
        let speed = max(0.65, 1.5 - 0.09 * Double(i))
        let looks = i <= 2 ? 1 : 2
        let fakes = i >= 7 ? 2 : (i >= 4 ? 1 : 0)
        var events = Array(repeating: false, count: looks) + Array(repeating: true, count: fakes)
        events.shuffle()
        var lists = Array(repeating: [Turn](), count: n)
        var t = i == 0 ? 2.4 : Double.random(in: 1.6...2.6)
        for fake in events {
            let turnTime = speed * (i >= 2 ? Double.random(in: 0.75...1.3) : 1)
            let pause = i >= 5 && Double.random(in: 0...1) < (i >= 8 ? 0.6 : 0.4) ? Double.random(in: 0.3...0.8) : 0
            let hold = fake ? Double.random(in: 0.15...0.4) : Double.random(in: 0.9...1.3)
            let depth = fake ? Double.random(in: 0.35...0.6) : 1
            // Who turns: one watcher, or from stage 6 sometimes two or all of them at once.
            var who = [Int.random(in: 0..<n)]
            if !fake && n >= 2 && i >= 5 && Double.random(in: 0...1) < (i >= 8 ? 0.5 : 0.3) {
                who = Array(Array(0..<n).shuffled().prefix(i >= 8 && Bool.random() ? n : 2))
            }
            for w in who { lists[w].append(Turn(start: t, turn: turnTime, pause: pause, hold: hold, depth: depth)) }
            // Dance until the next turn. A fake can be followed quickly by a real one.
            let gap = fake ? Double.random(in: 0.4...1.2)
                           : (i == 0 ? 2.4 : Double.random(in: max(1.2, 2.2 - 0.1 * Double(i))...3.0))
            t += turnTime + pause + hold + 0.5 + gap
        }
        finalStart = t
        for w in 0..<n { lists[w].append(Turn(start: t, turn: speed, hold: .infinity, back: 0)) }
        turns = lists
        // The last freeze: the turn, then about a second and a half of standing still before the snap.
        liveDuration = t + speed + 1.5
        return looks
    }

    /// How many moves someone dancing non-stop gets this round: one a second while every watcher is less than
    /// halfway round, from the start of the telegraph (the same rules as `checkDance`).
    private func countBeats() -> Int {
        var n = 0, last = -100.0, t = -telegraphDuration
        while t < liveDuration {
            let nearest = watchers.indices.map { abs(facing($0, t)) }.max() ?? 0
            if nearest < 0.5 && t - last >= 1.0 {
                n += 1
                last = t
            }
            t += 1.0 / 30
        }
        return max(3, n)
    }

    private static func ease(_ x: Double) -> Double {
        let c = min(1, max(0, x))
        return c * c * (3 - 2 * c)
    }

    /// How far watcher `w` has turned at time `t`: 0 = its back, 1 = looking at the players. Negative while it
    /// turns back again (the WatcherView shows "Dance!" then, not "Uh-oh!").
    private func facing(_ w: Int, _ t: Double) -> Double {
        guard w < turns.count else { return 0 }
        for tr in turns[w] {
            let e = t - tr.start
            guard e >= 0 else { continue }
            let mid = tr.pause > 0 ? min(tr.depth, 0.45) : tr.depth
            let toMid = tr.turn * mid / tr.depth
            if e < toMid { return mid * Self.ease(e / toMid) }
            if e < toMid + tr.pause { return mid }
            if e < tr.turn + tr.pause { return mid + (tr.depth - mid) * Self.ease((e - toMid - tr.pause) / max(0.01, tr.turn - toMid)) }
            if e < tr.turn + tr.pause + tr.hold { return tr.depth }
            let b = e - (tr.turn + tr.pause + tr.hold)
            if b < tr.back { return -tr.depth * (1 - Self.ease(b / tr.back)) }
        }
        return 0
    }

    /// The round's clock: the telegraph (dancing already) runs up to 0, the live part from 0.
    private func clock(_ phase: RoundPhase, elapsed: Double) -> Double {
        switch phase {
        case .telegraph: return elapsed - telegraphDuration
        case .live: return elapsed
        case .frozen: return liveDuration
        }
    }

    /// How far the joints moved between two poses, on average, in body heights (for dance moves). Across is in
    /// picture widths, so it's stretched by the picture's shape: side to side used to count about half.
    private func travel(_ a: Pose, _ b: Pose) -> CGFloat {
        var sum: CGFloat = 0, n: CGFloat = 0
        let h = max(b.height, 0.05)
        for (j, pt) in b.points {
            guard let q = a[j] else { continue }
            sum += hypot((pt.x - q.x) * aspect, pt.y - q.y) / h
            n += 1
        }
        return n >= 4 ? sum / n : 0
    }

    func tick(phase: RoundPhase, elapsed: Double, players: [Player]) {
        guard phase != .frozen else { return }
        let t = clock(phase, elapsed: elapsed)
        let step = lastTick.map { min(0.25, max(0, t - $0)) } ?? 0
        lastTick = t
        let faces = (0..<watchers.count).map { abs(facing($0, t)) }
        let nearest = faces.max() ?? 0
        let looking = faces.filter { $0 >= 0.97 }.count
        // "Uh-oh" as a watcher starts to turn round; a slide whistle down on the freeze (the music stops) and up
        // again once every watcher has turned away (the music carries on).
        let turning = faces.contains { $0 >= 0.03 }
        if turning && !wasTurning { SoundFX.shared.turning() }
        wasTurning = turning
        if looking > 0 && !frozenNow {
            frozenNow = true
            lookStart = t
            freezes += 1
            still = [:]
            over = [:]
            checked = [:]
            caughtNow = []
            SoundFX.shared.freeze()
        } else if frozenNow && looking == 0 && nearest < 0.5 {
            frozenNow = false
            awardStatues(t: t)
            SoundFX.shared.dance()
        }
        for p in players {
            guard let pose = p.pose else { continue }
            seen.insert(p.id)
            if let h = pose.head { heads[p.id] = h }
            var recent = history[p.id] ?? []
            recent.append((t: t, pose: pose))
            recent.removeAll { t - $0.t > 0.6 }
            history[p.id] = recent
            // The game ticks 30 times a second; a camera frame only counts once (a hot phone's camera is slower).
            // The very same points a tenth of a second later count again, so a body held perfectly still (the
            // simulator's) is still checked and can earn its statue points.
            var last = frames[p.id] ?? []
            let fresh = last.last?.points != pose.points || (freshAt[p.id].map { t - $0 >= 0.1 } ?? true)
            inView += step
            if fresh {
                freshCount += 1
                freshAt[p.id] = t
                last.append(pose)
                if last.count > 5 { last.removeFirst(last.count - 5) }
                frames[p.id] = last
            }
            if looking > 0 {
                if fresh { noteWobble(p.id) }
                if fresh && t - lookStart >= grace { checkStill(p.id, t: t, watching: looking) }
            } else if !frozenNow && nearest < 0.5 {
                checkDance(p.id, pose, t: t, recent: recent)
            }
            // The hips' usual height (the shoulders' when only the upper body is seen), to spot jumps and squats.
            if let y = (upper ? pose.shoulderMid : pose.hipMid)?.y {
                if let old = level[p.id] {
                    let k = CGFloat(min(1, max(0, t - old.t) / 1.2))
                    level[p.id] = (y: old.y + (y - old.y) * k, t: t)
                } else {
                    level[p.id] = (y: y, t: t)
                }
            }
        }
    }

    /// Dancing: one move counts about once a second, worth 1 for any move, 2 with a hand up high or a big move, 3 for
    /// a jump or a squat, or both hands up in a big move. Moves worth `topDance` on average all round make the full
    /// dance points.
    private func checkDance(_ id: Int, _ pose: Pose, t: Double, recent: [(t: Double, pose: Pose)]) {
        guard t - (lastAward[id] ?? -10) >= 1.0,
              let old = recent.first(where: { t - $0.t <= 0.35 }), t - old.t >= 0.2 else { return }
        let m = travel(old.pose, pose)
        guard m >= 0.05 else { return }
        let ups = pose.head.map { hd in [pose[.leftWrist], pose[.rightWrist]].compactMap { $0 }.filter { $0.y < hd.y }.count } ?? 0
        var hop: CGFloat = 0
        if !upper, let y = pose.hipMid?.y, let base = level[id]?.y { hop = (y - base) / max(0.05, pose.height) }
        let value: Int
        let word: String
        if hop < -0.07 {
            value = 3
            word = "Jump!"
        } else if hop > 0.12 {
            value = 3
            word = "Squat!"
        } else if ups >= 2 && m >= 0.09 {
            value = 3
            word = "Super!"
        } else if ups >= 1 || m >= 0.12 {
            value = 2
            word = ups >= 1 ? "Arms up!" : "Big move!"
        } else {
            value = 1
            word = "Groove!"
        }
        lastAward[id] = t
        moves[id, default: 0] += 1
        let total = danceValue[id, default: 0] + value
        danceValue[id] = total
        let had = danceWon[id] ?? 0
        let now = min(Self.danceMax, Self.danceMax.times(CGFloat(Double(total) / (Self.topDance * Double(danceBeats)))))
        let added = now - had
        danceWon[id] = now
        points[id] = (points[id] ?? 0) + added
        pops.append((id: id, text: added > 0 ? "\(added.signed) \(word)" : "Dance max!", good: true, at: t))
        SoundFX.shared.plus(value)
    }

    /// The body in parts for the freeze check, and how far each part may move on stage 1, in body heights: the head
    /// and the body by their joints' average, an arm or a leg by its furthest joint (elbow or wrist, knee or ankle).
    /// `mirror` is the other arm or leg: Vision sometimes swaps left and right for a moment, which isn't a move.
    private static let stillParts: [(joints: [Joint], mirror: [Joint], limit: CGFloat, average: Bool, legs: Bool)] = [
        ([.nose, .leftEye, .rightEye, .leftEar, .rightEar], [], 0.04, true, false),
        ([.neck, .leftShoulder, .rightShoulder, .root, .leftHip, .rightHip], [], 0.03, true, false),
        ([.leftElbow, .leftWrist], [.rightElbow, .rightWrist], 0.055, false, false),
        ([.rightElbow, .rightWrist], [.leftElbow, .leftWrist], 0.055, false, false),
        ([.leftKnee, .leftAnkle], [.rightKnee, .rightAnkle], 0.05, false, true),
        ([.rightKnee, .rightAnkle], [.leftKnee, .leftAnkle], 0.05, false, true),
    ]

    /// Each joint's middle position over a few camera frames: one bad frame from Vision can't move it. A joint
    /// counts when it was seen in most of them.
    private static func steady(_ frames: [Pose]) -> [Joint: CGPoint] {
        var out: [Joint: CGPoint] = [:]
        for j in Joint.allCases {
            let pts = frames.compactMap { $0[j] }
            guard !pts.isEmpty, pts.count * 2 > frames.count else { continue }
            let xs = pts.map(\.x).sorted(), ys = pts.map(\.y).sorted()
            out[j] = CGPoint(x: xs[xs.count / 2], y: ys[ys.count / 2])
        }
        return out
    }

    /// How far a limb's joints moved from the statue, in body heights (across is in picture widths, so it's
    /// stretched by the picture's shape): the furthest one, or the average for the head and body. Each joint's move
    /// is measured against the wobble its camera shows (`limit` gives the smallest limit for it). A wrist or ankle
    /// that jumped further than its forearm or shin could swing with the elbow or knee still is Vision losing the
    /// hand or foot, not a move, so it's left out.
    private func shift(_ joints: [Joint], from ref: [Joint: CGPoint], to now: [Joint: CGPoint], height h: CGFloat,
                       average: Bool, limit: (Joint) -> CGFloat) -> CGFloat? {
        var raw: [(joint: Joint, d: CGFloat)] = []
        for j in joints {
            guard let a = ref[j], let b = now[j] else { continue }
            raw.append((j, hypot((b.x - a.x) * aspect, b.y - a.y) / h))
        }
        guard !raw.isEmpty else { return nil }
        if !average, raw.count == 2, let m0 = ref[joints[0]], let e0 = ref[joints[1]] {
            let segment = hypot((e0.x - m0.x) * aspect, e0.y - m0.y) / h
            if raw[1].d > 2.2 * segment + raw[0].d { raw.removeLast() }
        }
        // Each as a share of its own limit: over 1 is a move.
        let d = raw.map { $0.d / limit($0.joint) }
        return average ? d.reduce(0, +) / CGFloat(d.count) : d.max()
    }

    /// A player's camera wobble for a joint, in body heights: from the frame-to-frame jitter while frozen (the
    /// middle of the last 40 second differences; for steady noise that's 2.9 times the wobble). Nil until there are
    /// enough frames.
    private func wobbleOf(_ id: Int, _ j: Joint) -> CGFloat? {
        guard let w = wobble[id]?[j], w.count >= 8 else { return nil }
        return w.sorted()[w.count / 2] / 2.9
    }

    /// Notes a player's jitter while frozen: how far each joint's last three camera frames are from a straight line.
    /// Standing still, that's the camera's wobble; a smooth, slow move hardly shows in it.
    private func noteWobble(_ id: Int) {
        guard let f = frames[id], f.count >= 3 else { return }
        let a = f[f.count - 3], b = f[f.count - 2], c = f[f.count - 1]
        let h = max(0.08, c.height)
        var list = wobble[id] ?? [:]
        for j in Joint.allCases {
            guard let p0 = a[j], let p1 = b[j], let p2 = c[j] else { continue }
            let jitter = hypot((p2.x - 2 * p1.x + p0.x) * aspect, p2.y - 2 * p1.y + p0.y) / h
            var w = list[j] ?? []
            w.append(jitter)
            if w.count > 40 { w.removeFirst(w.count - 40) }
            list[j] = w
        }
        wobble[id] = list
    }

    /// The parts of the body that moved off the statue, and the joints to light up red for them. A part moves when it
    /// goes further than its limit for the stage, or three and a half times its camera wobble if that's more (up to two
    /// and a half times the limit).
    private func movedParts(_ id: Int, _ ref: [Joint: CGPoint], _ now: [Joint: CGPoint], height h: CGFloat) -> [CGPoint] {
        var moved: [CGPoint] = []
        for part in Self.stillParts where !(upper && part.legs) {
            let base = part.limit * strictness
            let limit: (Joint) -> CGFloat = { j in min(2.5 * part.limit, max(base, 3.5 * (self.wobbleOf(id, j) ?? 0))) }
            guard var d = shift(part.joints, from: ref, to: now, height: h, average: part.average, limit: limit) else { continue }
            // Compared with the other arm or leg too: Vision swapping left and right for a moment isn't a move.
            if !part.mirror.isEmpty {
                let other = Dictionary(uniqueKeysWithValues: zip(part.joints, part.mirror).compactMap { a, b in ref[b].map { (a, $0) } })
                if let swapped = shift(part.joints, from: other, to: now, height: h, average: false, limit: limit) { d = min(d, swapped) }
            }
            if d > 1 { moved += part.joints.compactMap { now[$0] } }
        }
        return moved
    }

    /// Frozen: a player is caught when any part of their body moves off the statue they made once the grace was
    /// over (a few centimetres: see `stillParts`), for three camera frames in a row, so a real move and not a
    /// flicker. Each catch takes a point for every watcher looking (about twice a second at most) and the freeze's
    /// statue points; then the player must hold still from where they are now.
    private func checkStill(_ id: Int, t: Double, watching: Int) {
        guard let recent = frames[id], recent.count >= 3 else { return }
        let now = Self.steady(recent)
        guard let ref = still[id] else {
            still[id] = (points: now, height: max(0.08, recent[recent.count - 1].height))
            return
        }
        checked[id, default: 0] += 1
        guard t - (lastCaught[id] ?? -10) >= 0.5 else { return }
        let moved = movedParts(id, ref.points, now, height: ref.height)
        guard !moved.isEmpty else {
            over[id] = 0
            return
        }
        over[id, default: 0] += 1
        guard (over[id] ?? 0) >= 3 else { return }
        over[id] = 0
        lastCaught[id] = t
        still[id] = (points: now, height: ref.height)
        caughtNow.insert(id)
        caughtTimes[id, default: 0] += 1
        let have = points[id] ?? 0
        let lost = min(have, Points(watching))
        points[id] = have - lost
        caughtLost[id, default: 0] += lost
        if t >= finalStart { finalMovers[id] = moved }
        // What it cost, like the dance and statue pops ("−1.0 Moved!"); with nothing left to lose it still says so.
        pops.append((id: id, text: lost > 0 ? "\((-lost).signed) Moved!" : "Moved!", good: false, at: t))
        SoundFX.shared.minus()
    }

    /// A freeze is over: everyone who held still all through it (and was seen doing it) gets its statue points.
    private func awardStatues(t: Double) {
        let k = freezes - 1
        guard k >= 0, k < shares.count - 1 else { return }
        var any = false
        for (id, n) in checked where n >= Self.seenStill && !caughtNow.contains(id) {
            statueWon[id, default: 0] += shares[k]
            statuesHeld[id, default: 0] += 1
            points[id] = (points[id] ?? 0) + shares[k]
            pops.append((id: id, text: "\(shares[k].signed) Statue!", good: true, at: t))
            any = true
        }
        if any { SoundFX.shared.plus(2) }
    }

    func items(phase: RoundPhase, progress: Double) -> [DrawItem] {
        let t = clock(phase, elapsed: phase == .telegraph ? progress * telegraphDuration : progress * liveDuration)
        var out: [DrawItem] = []
        // "Teapot pose!": "Freeze as a" read badly before some names ("a Airplane", "a Muscles").
        let label = statuePose.map { "\($0.name) pose!" } ?? ""
        for w in watchers.indices {
            let f = phase == .frozen ? 1 : facing(w, t)
            // The statue pose's card shows from just before the last turn.
            let showCard = w == 0 && statuePose != nil && t >= finalStart - 1.5
            out.append(.watcher(look: watchers[w].rawValue, facing: f, slot: w, count: watchers.count,
                                card: showCard ? card : [:], label: label))
        }
        // Points popping up over each player's head as they happen.
        if phase != .frozen {
            for pop in pops where t >= pop.at && t - pop.at < 0.8 {
                guard let head = heads[pop.id] else { continue }
                let age = CGFloat(t - pop.at)
                out.append(.popText(center: CGPoint(x: head.x, y: max(0.06, head.y - 0.16 - 0.08 * age)),
                                    text: pop.text, good: pop.good, size: 0.085))
            }
        }
        return out
    }

    func judge(poses: [Int: Pose], outlines: [Int: [CGPoint]], players: [Player], settings: GameSettings) -> [Int: RoundResult] {
        var out: [Int: RoundResult] = [:]
        let looker = watchers.first ?? .tiger
        let looks = max(0, shares.count - 1), last = shares.last ?? 0
        if inView > 1 {
            let rate = Int((Double(freshCount) / inView).rounded())
            Diagnostics.log("Statue Tag stage \(stage + 1): \(rate) camera frames a second, \(caughtTimes.values.reduce(0, +)) catches")
        }
        for p in players {
            guard seen.contains(p.id) else {
                out[p.id] = RoundResult.notSeen
                continue
            }
            var r = RoundResult()
            r.streakEligible = true
            var total = points[p.id] ?? 0
            let danced = moves[p.id] ?? 0, times = caughtTimes[p.id] ?? 0, held = statuesHeld[p.id] ?? 0
            r.lines = [ScoreLine(danced == 0 ? "No dance moves" : "Danced " + Judge.count(danced, "1 move", "moves"),
                                 danceWon[p.id] ?? 0, symbol: "music.note"),
                       // Short lines: a card with four of them has no room to wrap.
                       ScoreLine("Statues: \(held) of \(looks)", statueWon[p.id] ?? 0, symbol: "figure.stand")]
            // The last freeze, up to the snap: still all through it, and from stage 7 in the statue pose.
            let stillAtSnap = !caughtNow.contains(p.id) && (checked[p.id] ?? 0) >= Self.seenStill
            var poseOK = true
            if let target = statuePose {
                var score: CGFloat = 0
                if let pose = poses[p.id], let s = PoseMatch.similarity(target.points, PoseMatch.hu(pose, aspect: aspect), upper: upper) {
                    score = s.score
                }
                poseOK = score >= 0.65
            }
            let finalOK = stillAtSnap && poseOK
            if finalOK { total += last }
            let word: String
            if let target = statuePose {
                word = !poseOK ? "Not the \(target.name) pose" : (finalOK ? "\(target.name) pose at the snap" : "Moved at the snap")
            } else {
                word = finalOK ? "Still at the snap" : "Moved at the snap"
            }
            r.lines.append(ScoreLine(word, finalOK ? last : 0, symbol: "camera.fill"))
            if times > 0 {
                r.lines.append(ScoreLine("Caught moving" + (times > 1 ? " ×\(times)" : ""), -(caughtLost[p.id] ?? 0),
                                         art: looker.front))
            }
            r.delta = total
            r.clean = times == 0 && held == looks && finalOK
            r.hitPoints = finalMovers[p.id] ?? []
            if times == 0, let pose = poses[p.id] { r.goodPoints = Array(pose.points.values) }
            r.note = times > 0 ? "Caught moving!" : (r.clean ? (total >= 9 ? "Perfect statue!" : "Statue star!") : "Keep still!")
            out[p.id] = r
        }
        return out
    }

    func banner(phase: RoundPhase) -> String {
        switch phase {
        case .telegraph: return "Dance!"
        // The watchers say "Dance!" and "FREEZE!" themselves, so nothing covers them while playing.
        case .live: return ""
        case .frozen: return "SNAP!"
        }
    }
}

// MARK: - Funny Faces

/// A face to copy. Checked from face landmarks at the snapshot, so it works best close up (tabletop).
/// The last three are double faces, from stage 5.
enum FaceGoal: Int, CaseIterable {
    case bigO, sleepy, wink, tilt, peek, cheeky, tiltO, sleepyTilt, peekO

    var title: String {
        switch self {
        case .bigO: return "Big O mouth!"
        case .sleepy: return "Sleepy eyes!"
        case .wink: return "Wink!"
        case .tilt: return "Tilt your head!"
        case .peek: return "Look to the side!"
        case .cheeky: return "Wink + big O!"
        case .tiltO: return "Tilt + big O!"
        case .sleepyTilt: return "Sleepy + tilt!"
        case .peekO: return "Look aside + big O!"
        }
    }

    var isDouble: Bool { rawValue >= FaceGoal.cheeky.rawValue }

    // What the prompt face shows.
    var oMouth: Bool { [.bigO, .cheeky, .tiltO, .peekO].contains(self) }
    var winks: Bool { self == .wink || self == .cheeky }
    var sleeps: Bool { self == .sleepy || self == .sleepyTilt }
    var tilts: Bool { self == .tilt || self == .tiltO || self == .sleepyTilt }
    var peeks: Bool { self == .peek || self == .peekO }

    private static func eyeShut(_ e: CGFloat) -> CGFloat { clamp((0.25 - e) / 0.08, 0, 1) }
    private static func eyeOpen(_ e: CGFloat) -> CGFloat { clamp((e - 0.12) / 0.1, 0, 1) }

    func matches(_ f: VisionJobs.FaceReading) -> Bool {
        let mouthOpen = f.mouthOpen > 0.09
        let closedA = f.eyeA < 0.17, closedB = f.eyeB < 0.17
        let openA = f.eyeA > 0.22, openB = f.eyeB > 0.22
        let wink = (closedA && openB) || (closedB && openA)
        let tilted = abs(f.roll) > 0.26, sideways = abs(f.yaw) > 0.3
        switch self {
        case .bigO: return mouthOpen
        case .sleepy: return closedA && closedB
        case .wink: return wink
        case .tilt: return tilted
        case .peek: return sideways
        case .cheeky: return wink && mouthOpen
        case .tiltO: return tilted && mouthOpen
        case .sleepyTilt: return closedA && closedB && tilted
        case .peekO: return sideways && mouthOpen
        }
    }

    /// 0...1: how close the face is, for partial points.
    func closeness(_ f: VisionJobs.FaceReading) -> CGFloat {
        let o = clamp(f.mouthOpen / 0.09, 0, 1)
        let sleepy = (Self.eyeShut(f.eyeA) + Self.eyeShut(f.eyeB)) / 2
        let wink = max(Self.eyeShut(f.eyeA) * Self.eyeOpen(f.eyeB), Self.eyeShut(f.eyeB) * Self.eyeOpen(f.eyeA))
        let tilt = clamp(abs(f.roll) / 0.26, 0, 1), side = clamp(abs(f.yaw) / 0.3, 0, 1)
        switch self {
        case .bigO: return o
        case .sleepy: return sleepy
        case .wink: return wink
        case .tilt: return tilt
        case .peek: return side
        case .cheeky: return min(wink, o)
        case .tiltO: return min(tilt, o)
        case .sleepyTilt: return min(sleepy, tilt)
        case .peekO: return min(side, o)
        }
    }

    /// Faces a stage can ask for: the easy ones first, then winks and looking aside, then doubles.
    static func pool(level: Int) -> [FaceGoal] {
        var p: [FaceGoal] = [.bigO, .sleepy, .tilt]
        if level >= 1 { p.append(.peek) }
        if level >= 2 { p.append(.wink) }
        return p
    }

    static func doubles(level: Int) -> [FaceGoal] {
        level >= 6 ? [.cheeky, .tiltO, .sleepyTilt, .peekO] : [.cheeky, .tiltO]
    }
}

final class FunnyFacesMode: GameMode {
    let kind = ModeKind.funnyFaces
    private(set) var telegraphDuration = 3.0
    private(set) var liveDuration = 2.0
    private var goal: FaceGoal = .bigO
    private var lastGoal: FaceGoal?
    private var faces: [Int: VisionJobs.FaceReading] = [:]

    var needsFaces: Bool { true }

    func startRound(_ ctx: RoundContext) {
        let i = ctx.level, r = ctx.round
        // Double faces from stage 5: some rounds at first, nearly every round from stage 8.
        let doubleChance: Double = i >= 7 ? 0.8 : (i >= 5 ? 0.55 : (i >= 4 ? 0.4 : 0))
        let useDouble = Double.random(in: 0..<1) < doubleChance && r > 0
        let pool = (useDouble ? FaceGoal.doubles(level: i) : FaceGoal.pool(level: i)).filter { $0 != lastGoal }
        goal = pool.randomElement() ?? .bigO
        lastGoal = goal
        telegraphDuration = max(1.8, 2.8 - 0.08 * Double(i)) + ctx.settings.tvDelay
        liveDuration = max(1.3, 2.4 - 0.1 * Double(i) - 0.05 * Double(r)) + (goal.isDouble ? 0.4 : 0)
        faces = [:]
    }

    func setFaces(_ faces: [Int: VisionJobs.FaceReading]) { self.faces = faces }

    func items(phase: RoundPhase, progress: Double) -> [DrawItem] {
        [.facePrompt(goal.rawValue, live: phase != .telegraph)]
    }

    func judge(poses: [Int: Pose], outlines: [Int: [CGPoint]], players: [Player], settings: GameSettings) -> [Int: RoundResult] {
        var out: [Int: RoundResult] = [:]
        for p in players {
            var r = RoundResult()
            guard let f = faces[p.id] else {
                if poses[p.id] == nil { out[p.id] = .notSeen; continue }
                r.note = "Face hidden!"
                r.lines = [ScoreLine("Face hidden at the snap", 0, symbol: "eye.slash.fill")]
                out[p.id] = r
                continue
            }
            r.streakEligible = true
            if goal.matches(f) {
                r.delta = 10
                r.clean = true
                r.goodPoints = [f.center]
                r.note = ["Nailed it!", "So silly!", "Perfect copy!"].randomElement()!
                r.lines = [ScoreLine("Made the face: \(goal.title.replacingOccurrences(of: "!", with: ""))", 10, symbol: "face.smiling.inverse")]
            } else {
                // Close counts a little: up to 5, to a tenth.
                let close = goal.closeness(f)
                r.delta = min(5, Points(Double(close) * 6))
                r.note = r.delta >= 3 ? "Almost!" : "Nice try!"
                r.lines = [ScoreLine(r.delta > 0 ? "Nearly the face" : "Not the face", r.delta, symbol: "face.dashed")]
            }
            out[p.id] = r
        }
        return out
    }

    func banner(phase: RoundPhase) -> String {
        switch phase {
        case .telegraph: return goal.isDouble ? "Double face! Get ready..." : "Get ready..."
        case .live: return "MAKE THE FACE!"
        case .frozen: return "SNAP!"
        }
    }
}
