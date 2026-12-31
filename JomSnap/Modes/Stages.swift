import SwiftUI

// Stages for every game (Kelvin, 2026-12-11: "Expand all existing games mode to be full fledged like the dodge
// game with stages and proper incremental difficulty").
//
// Every game has 10 stages in five worlds of two. A world is a look (its own art and colors); every stage is
// harder than the one before, and each one says what's new on its tile ("The hole slides!"). Inside a match the
// rounds get harder too. Stars (1 to 3) are kept per game and stage, and the results screen offers the next stage.

/// A world's colors, for stage tiles and the how-to-play card.
enum WorldLook {
    case park, sky, fruit, night, gift, toy, lab, space, monster, storm
    case brick, wood, ice, stone, metal
    case neon, vault, jungle, lava, candy, ocean, gold, farm, snow, desert, haunted, beach, studio, disco, dojo

    var colors: [Color] {
        func c(_ r: Double, _ g: Double, _ b: Double) -> Color { Color(red: r, green: g, blue: b) }
        switch self {
        case .park: return [c(1.0, 0.55, 0.75), c(0.6, 0.45, 1.0)]
        case .sky: return [c(0.45, 0.9, 1.0), c(0.35, 0.65, 1.0)]
        case .fruit: return [c(0.6, 0.85, 0.2), c(0.95, 0.6, 0.1)]
        case .night: return [c(1.0, 0.55, 0.25), c(0.48, 0.24, 0.72)]
        case .gift: return [c(1.0, 0.35, 0.35), c(0.25, 0.5, 1.0)]
        case .toy: return [c(1.0, 0.76, 0.2), c(1.0, 0.36, 0.62)]
        case .lab: return [c(0.3, 0.85, 1.0), c(0.25, 0.31, 0.65)]
        case .space: return [c(0.35, 0.25, 0.8), c(0.08, 0.06, 0.25)]
        case .monster: return [c(0.35, 0.85, 0.55), c(0.18, 0.55, 0.35)]
        case .storm: return [c(0.48, 0.36, 1.0), c(0.17, 0.12, 0.35)]
        case .brick: return [c(0.95, 0.5, 0.3), c(0.7, 0.28, 0.2)]
        case .wood: return [c(0.85, 0.62, 0.35), c(0.55, 0.35, 0.2)]
        case .ice: return [c(0.6, 0.92, 1.0), c(0.3, 0.6, 0.95)]
        case .stone: return [c(0.7, 0.72, 0.78), c(0.38, 0.4, 0.5)]
        case .metal: return [c(0.55, 0.8, 0.9), c(0.25, 0.3, 0.45)]
        case .neon: return [c(1.0, 0.2, 0.6), c(0.35, 0.1, 0.6)]
        case .vault: return [c(1.0, 0.75, 0.25), c(0.55, 0.3, 0.1)]
        case .jungle: return [c(0.4, 0.85, 0.3), c(0.1, 0.45, 0.25)]
        case .lava: return [c(1.0, 0.55, 0.15), c(0.75, 0.12, 0.15)]
        case .candy: return [c(1.0, 0.6, 0.85), c(0.55, 0.85, 1.0)]
        case .ocean: return [c(0.2, 0.8, 0.95), c(0.1, 0.35, 0.75)]
        case .gold: return [c(1.0, 0.85, 0.3), c(0.95, 0.55, 0.1)]
        case .farm: return [c(0.75, 0.9, 0.35), c(0.85, 0.55, 0.3)]
        case .snow: return [c(0.85, 0.95, 1.0), c(0.45, 0.65, 0.95)]
        case .desert: return [c(1.0, 0.8, 0.45), c(0.85, 0.45, 0.25)]
        case .haunted: return [c(0.55, 0.45, 0.85), c(0.2, 0.15, 0.35)]
        case .beach: return [c(1.0, 0.85, 0.5), c(0.2, 0.75, 0.9)]
        case .studio: return [c(1.0, 0.45, 0.55), c(1.0, 0.75, 0.3)]
        case .disco: return [c(0.85, 0.35, 1.0), c(0.25, 0.55, 1.0)]
        case .dojo: return [c(0.95, 0.35, 0.3), c(0.3, 0.2, 0.25)]
        }
    }
}

/// One of a game's 10 stages.
struct GameStage: Hashable, Identifiable {
    let kind: ModeKind
    let index: Int

    static let count = 10

    var id: String { "\(kind.rawValue).\(index)" }
    var number: Int { index + 1 }
    /// Which of the game's five worlds (looks) this stage is in: two stages each.
    var world: Int { index / 2 }
    var title: String { StageBook.titles(kind)[index] }
    /// What's new or harder on this stage, for its tile and the how-to-play card.
    var twist: String { StageBook.twists(kind)[index] }
    var colors: [Color] { StageBook.worlds(kind)[world].colors }
    /// The stage tile's picture: one of our 3D models.
    var art: String { StageBook.art(kind, world: world) }
    var next: GameStage? { index + 1 < Self.count ? GameStage(kind: kind, index: index + 1) : nil }
    /// 0 on the first stage, 1 on the last.
    var hardness: CGFloat { CGFloat(index) / CGFloat(Self.count - 1) }

    static func all(_ kind: ModeKind) -> [GameStage] { (0..<count).map { GameStage(kind: kind, index: $0) } }
}

/// Names, twists, looks and art of every game's stages.
enum StageBook {
    static func titles(_ k: ModeKind) -> [String] {
        switch k {
        case .boxDodge: return ["Durian Stall", "Fruit Lane", "Spice Corner", "Chili Rush", "Toy Stall",
                                 "Firecracker Row", "Stormy Pier", "Meteor Night", "Ghost Alley", "Midnight Market"]
        case .holeInWall: return ["Brick Lane", "Old Town", "Barn Yard", "Tree House", "Ice Palace",
                                  "Snow Fort", "Castle Gate", "Dragon Keep", "Space Dock", "Robot Works"]
        case .statueTag: return ["Tiger's Turn", "Tiger Watch", "Tapir Trot", "Sleepy Tapir", "Orangutan Hour",
                                 "Treetop Dance", "Hornbill Hall", "Feather Floor", "Bear Beat", "Midnight Disco"]
        case .funnyFaces: return ["Photo Booth", "Selfie Stall", "Mask Shop", "Lantern Mirror", "Puppet Show",
                                 "Shadow Play", "Funny Fair", "Laugh House", "Star Stage", "Grand Show"]
        case .laserGrid: return ["Neon Club", "Disco Hall", "Bank Vault", "Gold Room", "Jungle Temple",
                                 "Snake Pit", "Ice Lab", "Frozen Core", "Volcano Base", "Lava Heart"]
        case .mirrorMe: return ["Dance Studio", "Ballet Room", "Disco Floor", "Roller Rink", "Robot Factory",
                                "Gear Room", "Ninja Dojo", "Temple Roof", "Superstar Stage", "Grand Finale"]
        case .paintSplat: return ["Balloon Stall", "Batik Shop", "Paint Lane", "Mural Wall", "Ink Alley",
                                 "Squid Corner", "Rainy Night", "Color Storm", "Lantern Paint", "Rainbow Market"]
        case .hotPotato: return ["Potato Cart", "Hot Oven", "Chili Stall", "Spice Pier", "Durian Drop",
                                 "Spiky Row", "Firecracker Fair", "New Year Night", "Bomb Squad", "Big Bang"]
        case .rubberBand: return ["Schoolyard", "Recess", "Kampung", "Village Fair", "Beach Day",
                                  "Sunset Pier", "Rooftop", "City Lights", "Moon Base", "Star Jump"]
        case .teamShape: return ["Coin Court", "Gold Rush", "Gem Stall", "Crystal Corner", "Star Garden",
                                 "Wish Hill", "Heart Park", "Love Lane", "Lantern Night", "Festival Sky"]
        case .rhythmDodge: return ["Beat Street", "Drum Alley", "Crate Club", "Box Bash", "Candy Disco",
                                   "Sugar Rush", "Ice Rink", "Frost Beat", "Space Rave", "Galaxy Drop"]
        case .bossBattle: return ["Durian Throne", "Durian Palace", "Chili Kitchen", "Fire Wok", "Storm Pier",
                                 "Thunder Bay", "Lantern Lane", "Ghost Hall", "Dragon Gate", "Dragon's Den"]
        case .superSave: return ["Takraw Court", "Kampung Cup", "Coconut Beach", "Surf Cup", "Ice Kacang Cup",
                                 "Frozen Goal", "Fruit Fight", "Market Mayhem", "Moonlight Match", "Moon Cup"]
        case .popUpPals: return ["Mousedeer Burrow", "Grassy Bank", "Bear Hollow", "Honey Hill", "Rainforest",
                                 "Treetops", "River Bank", "Mangrove Bay", "Night Zoo", "Midnight Zoo"]
        case .tugOfWar: return ["Sun Bear Camp", "Bear Hug", "Tapir Creek", "Muddy Bank", "Orangutan Camp",
                                 "Vine Valley", "Hornbill Hill", "Slippery Slope", "Tiger Den", "Tiger Cup"]
        }
    }

    static func twists(_ k: ModeKind) -> [String] {
        switch k {
        case .boxDodge: return ["Slow durians, side to side", "One more durian", "Chilies on the move", "Faster chilies",
                                "Toys fly on a slant", "Stars drift away", "Surprise turns sooner", "Two turns a round",
                                "A ghostly crowd", "Everything at once"]
        case .holeInWall: return ["Easy shapes", "A bit quicker", "New shapes", "Tighter holes", "The hole slides!",
                                  "It slides further", "Trickier shapes", "Faster walls", "Tightest holes", "Everything at once"]
        case .statueTag: return ["One slow watcher", "Quicker turns", "Surprise timing", "Two watchers!", "Fake turns!",
                                 "Sneaky pauses", "Freeze in a pose!", "Three watchers!", "Statues of steel", "Everything at once"]
        case .funnyFaces: return ["Easy faces", "Look to the side", "Winks join in", "Quicker faces", "Double faces!",
                                  "More doubles", "Faster faces", "Doubles every round", "Lightning faces", "Everything at once"]
        case .laserGrid: return ["Slow lasers", "One more laser", "A spinning laser", "Faster lasers", "Blinking lasers!",
                                 "More blinking", "Two spinners", "Laser maze", "Speed lasers", "Everything at once"]
        case .mirrorMe: return ["Easy poses", "Quicker copies", "Trickier poses", "Stricter judges", "Remember the pose!",
                                "Faster memory", "Two poses in a row!", "Trickier pairs", "Strictest judges", "Everything at once"]
        case .paintSplat: return ["Slow drops", "More drops", "Wobbly drops", "Faster drops", "Watch out: black ink!",
                                  "More ink", "Colors swap!", "Smaller drops", "Paint storm", "Everything at once"]
        case .hotPotato: return ["Slow hops", "Quicker hops", "Shorter fuse", "Bigger blast", "Sticky landings!",
                                 "Stickier", "Two hot potatoes!", "Faster hops", "Huge blast", "Everything at once"]
        case .rubberBand: return ["Ankle high", "A faster knot", "Shin high", "Duck lower", "Jump, then duck!",
                                  "Knee high", "A wiggly band", "Faster doubles", "Highest bands", "Everything at once"]
        case .teamShape: return ["Easy letters", "More letters", "Tricky letters", "Smaller coins", "The shape drifts!",
                                 "Quicker shapes", "Hard letters", "More coins", "Speed shapes", "Everything at once"]
        case .rhythmDodge: return ["Slow beat", "Faster beat", "Double slams", "More doubles", "A quick beat",
                                   "Four lanes", "Off-beat slams!", "Triple slams", "Fast and furious", "Everything at once"]
        case .bossBattle: return ["A sleepy boss", "Faster slams", "More slams", "A tougher boss", "Moving weak spots!",
                                  "Smaller spots", "Sliding slams!", "A big boss", "Boss rage", "The final boss"]
        case .superSave: return ["Slow shots", "Wider shots", "Curving shots", "Faster shots", "Don't touch the bombs!",
                                 "Wider and faster", "Two at once", "Curve balls", "Trick shots", "Everything at once"]
        case .popUpPals: return ["Slow pals", "Quicker pals", "Two at a time", "Spiky ones: don't bop!", "Faster pals",
                                 "More spiky ones", "Three at a time", "Speedy pals", "Sneaky pals", "Everything at once"]
        case .tugOfWar: return ["Slow heaves", "A quicker beat", "Get down!", "Stronger rivals", "Super heaves!",
                                "More super heaves", "Slippery ground!", "Fast and slippery", "Double-time finish", "Everything at once"]
        }
    }

    static func worlds(_ k: ModeKind) -> [WorldLook] {
        switch k {
        case .boxDodge: return [.park, .fruit, .gift, .lab, .monster]
        case .holeInWall: return [.brick, .wood, .ice, .stone, .metal]
        case .statueTag: return [.park, .farm, .jungle, .snow, .space]
        case .funnyFaces: return [.studio, .toy, .haunted, .ocean, .space]
        case .laserGrid: return [.neon, .vault, .jungle, .ice, .lava]
        case .mirrorMe: return [.studio, .disco, .lab, .dojo, .gold]
        case .paintSplat: return [.candy, .neon, .toy, .sky, .space]
        case .hotPotato: return [.lava, .fruit, .haunted, .gift, .storm]
        case .rubberBand: return [.park, .farm, .beach, .night, .space]
        case .teamShape: return [.gold, .ice, .night, .candy, .beach]
        case .rhythmDodge: return [.neon, .wood, .candy, .ice, .space]
        case .bossBattle: return [.haunted, .stone, .monster, .storm, .space]
        case .superSave: return [.park, .beach, .snow, .fruit, .space]
        case .popUpPals: return [.park, .farm, .jungle, .ocean, .space]
        case .tugOfWar: return [.park, .farm, .jungle, .snow, .space]
        }
    }

    /// The picture on a stage tile: the world's own art where the game has some, otherwise the game's tile art.
    static func art(_ k: ModeKind, world w: Int) -> String {
        let i = max(0, min(4, w))
        switch k {
        case .boxDodge: return BoxTheme.allCases[i].sprite(0)
        case .statueTag: return StatueWatcher.allCases[i].front
        case .hotPotato: return HotItem.allCases[i].sprite
        case .bossBattle: return BossLook.allCases[i].sprite
        case .rhythmDodge: return RhythmDodgeMode.crates[i]
        case .teamShape: return TeamShapeMode.tokens[i]
        case .tugOfWar: return TugOfWarMode.rivals[i]
        case .superSave: return SaveBall.world(i).sprite
        case .popUpPals: return PalLook.world(i).first?.sprite ?? k.art
        default: return k.art
        }
    }
}

/// Stars (1 to 3) earned on each game's stages, kept on the phone. Dodge & Grab keeps its old key, so stars
/// earned before 1.12 stay.
enum StageStars {
    private static func key(_ k: ModeKind) -> String {
        k == .boxDodge ? "JomSnap.stageStars" : "JomSnap.stageStars.\(k.rawValue)"
    }

    static func load() -> [ModeKind: [Int: Int]] {
        var out: [ModeKind: [Int: Int]] = [:]
        for k in ModeKind.allCases {
            let raw = UserDefaults.standard.dictionary(forKey: key(k)) as? [String: Int] ?? [:]
            var m: [Int: Int] = [:]
            for (s, v) in raw { if let i = Int(s) { m[i] = v } }
            if !m.isEmpty { out[k] = m }
        }
        return out
    }

    static func save(_ stars: [Int: Int], for k: ModeKind) {
        var raw: [String: Int] = [:]
        for (i, v) in stars { raw[String(i)] = v }
        UserDefaults.standard.set(raw, forKey: key(k))
    }
}
