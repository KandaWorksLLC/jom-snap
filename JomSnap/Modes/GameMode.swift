import SwiftUI

enum ModeKind: String, CaseIterable, Identifiable {
    case boxDodge, holeInWall, statueTag, funnyFaces
    case laserGrid, mirrorMe, paintSplat, hotPotato, rubberBand
    case teamShape, rhythmDodge, bossBattle
    // New in 1.12 (Kelvin, 2026-12-11: "Add a few more full fledged camera based games").
    case superSave, popUpPals, rocketPump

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
        case .rocketPump: return "Rocket Pump"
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
        case .rocketPump: return "Pump your arms to fuel your rocket. Stop in the green zone!"
        }
    }

    /// The scoring rules, one line for the how-to-play card. Every game scores a round from 0 to 10 (Kelvin,
    /// 2026-12-11: "Review all point systems and make sure they make sense"), so games compare fairly in Party
    /// mode and stage stars mean the same everywhere. Three clean rounds in a row add a +5 "On fire" bonus.
    var scoring: String {
        switch self {
        case .boxDodge: return "Clean dodge +6 · Star +2 each · Bonks cost dodge points (head: all 6)"
        case .holeInWall: return "Up to 10 for fitting the hole · A perfect fit is 10"
        case .statueTag: return "Dance moves +1, +2, +3 · Moving while watched −1 for each watcher looking"
        case .funnyFaces: return "The right face 10 · Close +1 to +5"
        case .laserGrid: return "Untouched 10 · Zapped arm or leg −3, body −5, head: no points"
        case .mirrorMe: return "Up to 10 for a close copy · The leader gets the copiers' average"
        case .paintSplat: return "Your color +2 · Wrong color −1 · Black ink −2 · Up to 10"
        case .hotPotato: return "Safe at the boom +7 · Got out from under it +3"
        case .rubberBand: return "Cleared +8, big clearance +2 · Nearly +3"
        case .teamShape: return "Team cover up to +6 · Your own coins up to +4"
        case .rhythmDodge: return "+1 per clean beat · No misses +2"
        case .bossBattle: return "Weak spot +2 (up to 3) · Dodged the lightning +4"
        case .superSave: return "Save +2 (5 shots) · Touched a bomb −2"
        case .popUpPals: return "Bop a pal +1 · Gold coin +3 · Spiky −2 · Up to 10"
        case .rocketPump: return "In the green zone 10 · Close +3 to +6 · Too much: it wobbles"
        }
    }

    /// Tile picture: a Kenney 3D model (CC0) rendered to a large transparent PNG.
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
        case .rocketPump: return "TileRocket"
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
        case .rocketPump: return "flame.circle.fill"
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
        case .rocketPump: return [c(0.35, 0.62, 1.0), c(0.92, 0.3, 0.45)]
        }
    }

    /// Shown with a NEW! badge on the game picker.
    var isNew: Bool { [.superSave, .popUpPals, .rocketPump].contains(self) }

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
        case .rocketPump: return RocketPumpMode()
        }
    }
}

/// One tile on the game menu.
enum MenuTile: Hashable {
    case mode(ModeKind)
    case party
}

/// The game picker in pages along the top of the screen, so players stay visible below it: two rows of 5 on a
/// wide screen, three rows of 2 upright (Kelvin, 2026-12-11: "Put more game tiles per screen"). The left and
/// right arrows move between pages and wrap around.
enum MenuPages {
    static let all: [MenuTile] = [.mode(.boxDodge), .mode(.holeInWall), .mode(.statueTag), .mode(.funnyFaces), .party,
                                  .mode(.superSave), .mode(.popUpPals), .mode(.rocketPump), .mode(.laserGrid), .mode(.mirrorMe),
                                  .mode(.paintSplat), .mode(.hotPotato), .mode(.rubberBand), .mode(.teamShape),
                                  .mode(.rhythmDodge), .mode(.bossBattle)]

    static func perPage(portrait: Bool) -> Int { portrait ? 6 : 10 }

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

/// Where the staging screen's tiles and arrows sit, in normalized screen coordinates (0...1 of the screen
/// the players watch). Kelvin wants the picker along the top, so the players stay in view underneath.
enum MenuLayout {
    static func rect(_ i: Int, count: Int, portrait: Bool = false) -> CGRect {
        let cols = portrait ? 2 : 5
        let rows = portrait ? 3 : 2
        let left: CGFloat = portrait ? 0.17 : 0.115, right: CGFloat = 1 - left
        let top: CGFloat = portrait ? 0.1 : 0.12, bottom: CGFloat = portrait ? 0.52 : 0.585
        let gapX: CGFloat = portrait ? 0.03 : 0.012, gapY: CGFloat = portrait ? 0.012 : 0.02
        let w = (right - left - gapX * CGFloat(cols - 1)) / CGFloat(cols)
        let h = (bottom - top - gapY * CGFloat(rows - 1)) / CGFloat(rows)
        // A short last row stays centered.
        let row = i / cols, col = i % cols
        let inRow = max(1, min(cols, count - row * cols))
        let shift = CGFloat(cols - inRow) * (w + gapX) / 2
        return CGRect(x: left + shift + CGFloat(col) * (w + gapX), y: top + CGFloat(row) * (h + gapY), width: w, height: h)
    }

    /// How much smaller a tile's contents are drawn than a full-size tile (two rows of tiles instead of one).
    static func tileScale(portrait: Bool) -> CGFloat { portrait ? 0.56 : 0.46 }

    static func tileIndex(at p: CGPoint, count: Int, portrait: Bool = false) -> Int? {
        (0..<count).first { rect($0, count: count, portrait: portrait).contains(p) }
    }

    /// The left (-1) or right (1) arrow, level with the tiles. A bit larger than it looks, so it's easy to hit.
    static func arrowRect(_ d: Int, portrait: Bool = false) -> CGRect {
        let w: CGFloat = portrait ? 0.16 : 0.105, h: CGFloat = portrait ? 0.14 : 0.26
        let cy: CGFloat = portrait ? 0.31 : 0.35
        let x: CGFloat = d < 0 ? 0.0 : 1 - w
        return CGRect(x: x, y: cy - h / 2, width: w, height: h)
    }
}

/// Where "Let's play!" sits on "Who's playing?": one big tile at the top middle, where the game tiles go
/// later, so any player can reach it with a raised hand (normalized screen coordinates, like MenuLayout).
enum IdentifyLayout {
    static func goRect(portrait: Bool = false) -> CGRect {
        portrait ? CGRect(x: 0.22, y: 0.1, width: 0.56, height: 0.19)
                 : CGRect(x: 0.37, y: 0.13, width: 0.26, height: 0.29)
    }
}

/// Where the results screen's choices sit: one row along the top, like the game picker used to be.
enum ResultsLayout {
    static func rect(_ i: Int, count: Int, portrait: Bool = false) -> CGRect {
        let cols = portrait ? 2 : max(1, count)
        let left: CGFloat = portrait ? 0.17 : 0.12, right: CGFloat = 1 - left
        let top: CGFloat = portrait ? 0.1 : 0.13, bottom: CGFloat = portrait ? 0.4 : 0.42
        let rows = portrait ? 2 : 1
        let gapX: CGFloat = portrait ? 0.03 : 0.015, gapY: CGFloat = 0.015
        let fullCols = portrait ? 2 : 5
        let w = (right - left - gapX * CGFloat(fullCols - 1)) / CGFloat(fullCols)
        let h = (bottom - top - gapY * CGFloat(rows - 1)) / CGFloat(rows)
        let row = i / cols, col = i % cols
        let inRow = max(1, min(cols, count - row * cols))
        let shift = CGFloat(fullCols - inRow) * (w + gapX) / 2
        return CGRect(x: left + shift + CGFloat(col) * (w + gapX), y: top + CGFloat(row) * (h + gapY), width: w, height: h)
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
    /// The part of the camera image actually on screen (the rest is cropped off). Shapes spawned outside it
    /// can't be seen, so spawns stay inside it.
    var visibleRect: CGRect = CGRect(x: 0, y: 0, width: 1, height: 1)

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
    /// The snapshot was taken this many seconds after the telegraph started (the round can be skipped early,
    /// so this can be well before the planned end). Games whose shapes move on a schedule judge where the
    /// shapes were then, not where they would have ended up.
    func setFreeze(at secondsIntoRound: Double)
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
    var tally: [Int: Int] { get }
}

extension GameMode {
    var quietLiveHUD: Bool { false }
    var jomFrom: Double { 0 }
    var freezing: Bool? { nil }
    var tally: [Int: Int] { [:] }
    var needsOutlines: Bool { false }
    var needsFaces: Bool { false }
    func setFaces(_ faces: [Int: VisionJobs.FaceReading]) {}
    func tick(phase: RoundPhase, elapsed: Double, players: [Player]) {}
    func setFreeze(at secondsIntoRound: Double) {}
}

func clamp(_ v: CGFloat, _ lo: CGFloat, _ hi: CGFloat) -> CGFloat { min(hi, max(lo, v)) }

extension CGRect {
    /// The same point pulled inside this rect, so a spawn in the cropped-off part of the picture is moved
    /// to the nearest spot players can actually see.
    func holding(_ p: CGPoint) -> CGPoint {
        CGPoint(x: clamp(p.x, minX, maxX), y: clamp(p.y, minY, maxY))
    }
}

// MARK: - Dodge & Grab stages

/// The box buddies' looks, one per world: Kenney models (CC0) rendered to PNG, eight of each (Cube Pets, Food,
/// Holiday, Space and Graveyard kits). They replaced the buddies drawn in code (Kelvin, 2026-12-11: "Use proper
/// free art assets instead of vector art in all game modes").
enum BoxTheme: String, CaseIterable {
    case jelly, fruit, gift, robot, monster

    var sprites: [String] {
        switch self {
        case .jelly: return ["PetBunny", "PetCat", "PetDog", "PetPig", "PetKoala", "PetPanda", "PetMonkey", "PetElephant"]
        case .fruit: return ["FoodWatermelon", "FoodPineapple", "FoodApple", "FoodOrange", "FoodBanana", "FoodLemon", "FoodPear", "FoodCoconut"]
        case .gift: return ["GiftCubeA", "GiftRectA", "GiftRoundA", "GiftCubeB", "GiftRectB", "GiftRoundB", "GiftGingerbread", "GiftSnowman"]
        case .robot: return ["SpaceUfoA", "SpaceAstro", "SpaceUfoB", "SpaceMeteor", "SpaceUfoC", "SpaceUfoD"]
        case .monster: return ["SpookyGhost", "SpookySkeleton", "SpookyZombie", "SpookyVampire", "SpookyPumpkin", "SpookyOrc", "SpookyKeeper", "SpookyPumpkinTall"]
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

    var theme: BoxTheme { [BoxTheme.jelly, .fruit, .gift, .robot, .monster][rawValue / 2] }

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
    private var visible = CGRect(x: 0, y: 0, width: 1, height: 1)
    /// When the snapshot was taken, seconds after the telegraph started (the planned end unless skipped).
    private var freezeAt: Double = .infinity
    /// This round's moving boxes change direction mid-round.
    private var turns = false

    func startRound(_ ctx: RoundContext) {
        stage = ctx.stage
        aspect = ctx.aspect
        visible = ctx.visibleRect
        collected = []
        let r = ctx.round
        telegraphDuration = max(2.0, 2.8 - Double(r) * 0.08) + ctx.settings.tvDelay
        liveDuration = max(3.2, 4.2 - Double(r) * 0.1)
        freezeAt = endTime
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
        // Buddies bounce and spawn only in the part of the picture on screen, or they'd bonk from off-screen.
        let xLo = max(0.03, visible.minX), xHi = min(0.97, visible.maxX)
        xRange = xHi >= xLo ? xLo...xHi : visible.midX...visible.midX
        let yLo = max(top, visible.minY), yHi = min(bottom, visible.maxY)
        yRange = yHi >= yLo ? yLo...yHi : visible.midY...visible.midY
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
            let maxX = max(xRange.lowerBound, xRange.upperBound - w)
            let maxY = max(yRange.lowerBound, yRange.upperBound - hh)
            var rect = CGRect(x: xRange.lowerBound, y: yRange.lowerBound, width: w, height: hh)
            for _ in 0..<12 {
                if still, (i - moving) % 2 == 0, !ps.isEmpty {
                    // Every other still box sits on someone's spot, at head or chest height and a little to one
                    // side, so they have to lean, duck or step away.
                    let pose = ps[(i + Int.random(in: 0..<ps.count)) % ps.count]
                    let y = (Bool.random() ? pose.head?.y : pose.shoulderMid?.y) ?? pose.center.y
                    let x = pose.center.x + CGFloat.random(in: -0.8...0.8) * w
                    rect.origin = CGPoint(x: clamp(x - w / 2, xRange.lowerBound, maxX),
                                          y: clamp(y - hh / 2, yRange.lowerBound, maxY))
                } else {
                    rect.origin = CGPoint(x: CGFloat.random(in: xRange.lowerBound...maxX),
                                          y: CGFloat.random(in: yRange.lowerBound...maxY))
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
                c = visible.holding(CGPoint(x: clamp(cx + cos(a) * d * wf * wf, 0.06, 0.94),
                                            y: clamp(cy - abs(sin(a)) * d * 1.1, top + 0.03, bottom - 0.05)))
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
        // A drifting star bounces inside the visible part too, so it never drifts off-screen.
        let lo = max(0.06, visible.minX), hi = min(0.94, visible.maxX)
        return CGPoint(x: reflect(g.origin.x + g.vx * CGFloat(t), lo, max(lo, hi)),
                       y: clamp(g.origin.y + CGFloat(sin(t * 2.2 + g.phase)) * 0.012, visible.minY, visible.maxY))
    }

    private var endTime: Double { telegraphDuration + liveDuration }
    /// Where the buddies and stars were in the snapshot photo (the end, unless the round was skipped early).
    private var judgeTime: Double { min(freezeAt, endTime) }

    func setFreeze(at secondsIntoRound: Double) { freezeAt = secondsIntoRound }

    func items(phase: RoundPhase, progress: Double) -> [DrawItem] {
        let t: Double
        switch phase {
        case .telegraph: t = progress * telegraphDuration
        case .live: t = telegraphDuration + progress * liveDuration
        case .frozen: t = judgeTime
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
            let r = rect(b, t: judgeTime)
            return r.insetBy(dx: r.width * 0.08, dy: r.height * 0.08)
        }
        let stars = goodies.map { (center($0, t: judgeTime), $0.radius) }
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

            r.delta = Judge.dodgePoints(hit, outOf: 6) + grabbed * 2
            r.lines = Judge.dodgeLines(by.mapValues { k in
                let art = boxes[k].look.sprite
                return Judge.Toucher(name: ArtName.of(art), verb: "bonked", art: art)
            }, outOf: 6)
            if grabbed > 0 { r.lines.append(ScoreLine(Judge.count(grabbed, "Star"), grabbed * 2, art: "ItemStar")) }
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

/// Statue Tag's watcher, one per world: a Kenney model (CC0) seen from behind while it's green (dance!) and from
/// the front when it turns round (freeze!). Replaces the traffic light drawn in code.
enum StatueWatcher: Int, CaseIterable {
    case kid, cow, lion, penguin, astronaut

    private var name: String { ["Kid", "Cow", "Lion", "Penguin", "Astro"][rawValue] }
    var front: String { "Watcher\(name)" }
    var back: String { "Watcher\(name)Back" }
}

final class StatueTagMode: GameMode {
    let kind = ModeKind.statueTag
    private(set) var telegraphDuration = 1.6
    private(set) var liveDuration = 10.0

    // Statue Tag as Kelvin asked for it (2026-12-11): points live while dancing (+1, +2 or +3 by how hard the
    // move is), minus points live for every move while a watcher looks (each looking watcher takes one), the
    // watchers turn slowly instead of a timer, more watchers and less predictable turns stage by stage, and short
    // freezes, so it's more dancing than freezing. Every round is still 0 to 10.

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

    private var watchers: [StatueWatcher] = [.kid]
    /// Each watcher's turns this round. The last turn, all of them together, lasts until the snap.
    private var turns: [[Turn]] = []
    private var finalStart: Double = 7
    private var grace = 0.35
    private var freezeLimit: CGFloat = 0.06
    private var upper = false
    private var aspect: CGFloat = 16.0 / 9.0
    /// When the snapshot was taken, seconds after the telegraph started (the planned end unless skipped).
    private var freezeAt: Double = .infinity
    /// From stage 7 the statues hold a pose at the last freeze: the pose, and its card.
    private var statuePose: PoseTemplate?
    private var card: [Joint: CGPoint] = [:]
    private var lastPoseName: String?

    /// Round points so far (0...10), what dancing added and freezing took off, by player slot.
    private var points: [Int: Int] = [:]
    private var danceWon: [Int: Int] = [:]
    private var moves: [Int: Int] = [:]
    private var caughtLost: [Int: Int] = [:]
    private var caughtTimes: [Int: Int] = [:]
    private var finalMovers: [Int: [CGPoint]] = [:]
    /// Recent poses (for how far each player moved), the pose a frozen player must hold, and the hips' usual height.
    private var history: [Int: [(t: Double, pose: Pose)]] = [:]
    private var lastAward: [Int: Double] = [:]
    private var still: [Int: Pose] = [:]
    private var lastCaught: [Int: Double] = [:]
    private var level: [Int: (y: CGFloat, t: Double)] = [:]
    private var heads: [Int: CGPoint] = [:]
    private var pops: [(id: Int, text: String, good: Bool, at: Double)] = []
    private var seen: Set<Int> = []
    /// True from the moment a watcher looks until they have all turned away again (the music stops meanwhile).
    private var frozenNow = false
    private var lookStart: Double = 0
    private var wasTurning = false

    var jomFrom: Double { finalStart }
    var freezing: Bool? { frozenNow }
    var tally: [Int: Int] { points }

    func setFreeze(at secondsIntoRound: Double) { freezeAt = secondsIntoRound }

    func startRound(_ ctx: RoundContext) {
        let i = ctx.level
        upper = ctx.upperBody
        aspect = ctx.aspect
        // One watcher on stages 1 to 3, two on 4 to 7, three from stage 8; the world's own watcher comes first.
        let n = i <= 2 ? 1 : (i <= 6 ? 2 : 3)
        let first = StatueWatcher(rawValue: i / 2) ?? .kid
        watchers = (0..<n).map { StatueWatcher(rawValue: (first.rawValue + $0 * 2) % StatueWatcher.allCases.count) ?? .kid }
        plan(level: i, watchers: n)
        telegraphDuration = 1.6 + ctx.settings.tvDelay
        freezeAt = telegraphDuration + liveDuration
        // Players see the TV a moment late, so a frozen player has a moment more there.
        grace = max(0.25, 0.4 - 0.015 * Double(i)) + ctx.seenDelay
        freezeLimit = 0.065 - 0.002 * CGFloat(i) - (i >= 8 ? 0.008 : 0)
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
        danceWon = [:]
        moves = [:]
        caughtLost = [:]
        caughtTimes = [:]
        finalMovers = [:]
        history = [:]
        lastAward = [:]
        still = [:]
        lastCaught = [:]
        level = [:]
        heads = [:]
        pops = []
        seen = []
        frozenNow = false
        wasTurning = false
    }

    /// The round's turns. Slow, regular turns on stage 1; then quicker turns, surprise timing, fake turns that stop
    /// halfway, and sneaky pauses mid-turn, stage by stage. The freezes stay short (about a second).
    private func plan(level i: Int, watchers n: Int) {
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
        // The photo's moment on this clock, so an early skip freezes the watchers where they were.
        case .frozen: return min(liveDuration, freezeAt - telegraphDuration)
        }
    }

    /// How far the joints moved between two poses, on average, in body heights.
    private static func travel(_ a: Pose, _ b: Pose) -> (CGFloat, [CGPoint]) {
        var sum: CGFloat = 0, n: CGFloat = 0
        var far: [CGPoint] = []
        let h = max(b.height, 0.05)
        for (j, pt) in b.points {
            guard let q = a[j] else { continue }
            let d = hypot(pt.x - q.x, pt.y - q.y) / h
            sum += d
            n += 1
            if d > 0.1 { far.append(pt) }
        }
        return (n >= 4 ? sum / n : 0, far)
    }

    func tick(phase: RoundPhase, elapsed: Double, players: [Player]) {
        guard phase != .frozen else { return }
        let t = clock(phase, elapsed: elapsed)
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
            still = [:]
            SoundFX.shared.freeze()
        } else if frozenNow && looking == 0 && nearest < 0.5 {
            frozenNow = false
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
            if looking > 0 {
                if t - lookStart >= grace { checkStill(p.id, pose, t: t, watching: looking) }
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

    /// Dancing: one move counts about once a second, +1 for any move, +2 with a hand up high or a big move, +3 for
    /// a jump or a squat, or both hands up in a big move.
    private func checkDance(_ id: Int, _ pose: Pose, t: Double, recent: [(t: Double, pose: Pose)]) {
        guard t - (lastAward[id] ?? -10) >= 1.0,
              let old = recent.first(where: { t - $0.t <= 0.35 }), t - old.t >= 0.2 else { return }
        let m = Self.travel(old.pose, pose).0
        guard m >= 0.05 else { return }
        let ups = pose.head.map { hd in [pose[.leftWrist], pose[.rightWrist]].compactMap { $0 }.filter { $0.y < hd.y }.count } ?? 0
        var hop: CGFloat = 0
        if !upper, let y = pose.hipMid?.y, let base = level[id]?.y { hop = (y - base) / max(0.05, pose.height) }
        let award: Int
        let word: String
        if hop < -0.07 {
            award = 3
            word = "Jump!"
        } else if hop > 0.12 {
            award = 3
            word = "Squat!"
        } else if ups >= 2 && m >= 0.09 {
            award = 3
            word = "Super!"
        } else if ups >= 1 || m >= 0.12 {
            award = 2
            word = ups >= 1 ? "Arms up!" : "Big move!"
        } else {
            award = 1
            word = "Groove!"
        }
        lastAward[id] = t
        moves[id, default: 0] += 1
        let have = points[id] ?? 0
        let added = min(award, 10 - have)
        points[id] = have + added
        danceWon[id, default: 0] += added
        pops.append((id: id, text: added > 0 ? "+\(added) \(word)" : "10 max!", good: true, at: t))
        SoundFX.shared.plus(award)
    }

    /// Frozen: every move while a watcher looks takes a point for each watcher looking (about once a second at
    /// most), then the player must hold still from where they are now.
    private func checkStill(_ id: Int, _ pose: Pose, t: Double, watching: Int) {
        guard let ref = still[id] else {
            still[id] = pose
            return
        }
        guard t - (lastCaught[id] ?? -10) >= 0.8 else { return }
        let (m, movers) = Self.travel(ref, pose)
        guard m > freezeLimit else { return }
        lastCaught[id] = t
        still[id] = pose
        caughtTimes[id, default: 0] += 1
        let have = points[id] ?? 0
        let lost = min(have, watching)
        points[id] = have - lost
        caughtLost[id, default: 0] += lost
        if t >= finalStart { finalMovers[id] = movers.isEmpty ? Array(pose.points.values) : movers }
        pops.append((id: id, text: "−\(watching)", good: false, at: t))
        SoundFX.shared.minus()
    }

    func items(phase: RoundPhase, progress: Double) -> [DrawItem] {
        let t = clock(phase, elapsed: phase == .telegraph ? progress * telegraphDuration : progress * liveDuration)
        var out: [DrawItem] = []
        let label = statuePose.map { "Freeze as a \($0.name)!" } ?? ""
        for w in watchers.indices {
            let f = facing(w, t)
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
        let looker = watchers.first ?? .kid
        for p in players {
            guard seen.contains(p.id) else {
                out[p.id] = RoundResult.notSeen
                continue
            }
            var r = RoundResult()
            r.streakEligible = true
            // In the snapshot photo, or hiding out of it after dancing for points.
            let present = poses[p.id] != nil
            var total = points[p.id] ?? 0
            let danced = moves[p.id] ?? 0, times = caughtTimes[p.id] ?? 0
            r.lines = [ScoreLine(danced == 0 ? "No dance moves" : "Danced " + Judge.count(danced, "1 move", "moves"),
                                 danceWon[p.id] ?? 0, symbol: "music.note")]
            if times > 0 {
                r.lines.append(ScoreLine("Moved while a watcher looked" + (times > 1 ? " (\(times) times)" : ""),
                                         -(caughtLost[p.id] ?? 0), art: looker.front))
            }
            // From stage 7: the statue pose at the snap, +2 (inside the 10) or -2. Skipped before the last
            // freeze even started, there was no pose to hold yet, so it neither adds nor takes points.
            var poseOK = true
            if let target = statuePose, freezeAt - telegraphDuration >= finalStart {
                var score: CGFloat = 0
                if let pose = poses[p.id], let s = PoseMatch.similarity(target.points, PoseMatch.hu(pose, aspect: aspect), upper: upper) {
                    score = s.score
                }
                poseOK = score >= 0.65
                let change = poseOK ? min(2, 10 - total) : -min(2, total)
                total += change
                r.lines.append(ScoreLine(poseOK ? "Froze as a \(target.name)" : "Not the \(target.name) pose", change, symbol: "figure.stand"))
            }
            if !present {
                // Hiding out of the photo keeps only a token of the dance points, never a clean round.
                let capped = min(total, 2)
                r.lines.append(ScoreLine("Not in the photo", capped - total, symbol: "eye.slash.fill"))
                total = capped
            }
            r.delta = total
            r.clean = present && times == 0 && danced >= 3 && poseOK
            r.hitPoints = finalMovers[p.id] ?? []
            if times == 0, let pose = poses[p.id] { r.goodPoints = Array(pose.points.values) }
            r.note = !present ? "Where did you go?" : (times > 0 ? "Caught moving!" : (danced >= 6 ? "Dance machine!" : "Perfect statue!"))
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
                // Close counts a little: up to 5.
                let close = goal.closeness(f)
                r.delta = min(5, Int((close * 6).rounded(.down)))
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
