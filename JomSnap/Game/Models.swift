import SwiftUI
import UIKit
import Vision

// MARK: - Body joints (the 19 points Vision tracks per person)

enum Joint: String, CaseIterable, Hashable {
    case nose, leftEye, rightEye, leftEar, rightEar, neck
    case leftShoulder, rightShoulder, leftElbow, rightElbow, leftWrist, rightWrist
    case root, leftHip, rightHip, leftKnee, rightKnee, leftAnkle, rightAnkle

    var visionName: VNHumanBodyPoseObservation.JointName {
        switch self {
        case .nose: return .nose
        case .leftEye: return .leftEye
        case .rightEye: return .rightEye
        case .leftEar: return .leftEar
        case .rightEar: return .rightEar
        case .neck: return .neck
        case .leftShoulder: return .leftShoulder
        case .rightShoulder: return .rightShoulder
        case .leftElbow: return .leftElbow
        case .rightElbow: return .rightElbow
        case .leftWrist: return .leftWrist
        case .rightWrist: return .rightWrist
        case .root: return .root
        case .leftHip: return .leftHip
        case .rightHip: return .rightHip
        case .leftKnee: return .leftKnee
        case .rightKnee: return .rightKnee
        case .leftAnkle: return .leftAnkle
        case .rightAnkle: return .rightAnkle
        }
    }

    static let bones: [(Joint, Joint)] = [
        (.nose, .neck), (.leftEye, .nose), (.rightEye, .nose), (.leftEar, .leftEye), (.rightEar, .rightEye),
        (.neck, .leftShoulder), (.neck, .rightShoulder),
        (.leftShoulder, .leftElbow), (.leftElbow, .leftWrist),
        (.rightShoulder, .rightElbow), (.rightElbow, .rightWrist),
        (.neck, .root), (.root, .leftHip), (.root, .rightHip),
        (.leftHip, .leftKnee), (.leftKnee, .leftAnkle),
        (.rightHip, .rightKnee), (.rightKnee, .rightAnkle),
    ]

    var isLeg: Bool { [.leftKnee, .rightKnee, .leftAnkle, .rightAnkle].contains(self) }
}

// MARK: - Pose (normalized 0...1, origin top-left, as seen on screen)

struct Pose {
    let points: [Joint: CGPoint]
    let center: CGPoint
    let bounds: CGRect
    /// Estimated full body height in normalized screen units.
    let height: CGFloat
    /// What this person wears, read from the same camera frame (nil when their chest isn't in view).
    var clothes: ClothesPrint?

    init(points: [Joint: CGPoint]) {
        self.points = points
        let xs = points.values.map(\.x), ys = points.values.map(\.y)
        let minX = xs.min() ?? 0, maxX = xs.max() ?? 0, minY = ys.min() ?? 0, maxY = ys.max() ?? 0
        bounds = CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)

        let torso: [Joint] = [.neck, .root, .leftHip, .rightHip, .leftShoulder, .rightShoulder]
        let torsoPts = torso.compactMap { points[$0] }
        let src = torsoPts.isEmpty ? Array(points.values) : torsoPts
        let n = CGFloat(max(src.count, 1))
        center = CGPoint(x: src.map(\.x).reduce(0, +) / n, y: src.map(\.y).reduce(0, +) / n)

        var h = bounds.height
        let ankles = [points[.leftAnkle], points[.rightAnkle]].compactMap { $0 }
        if let nose = points[.nose], let low = ankles.max(by: { $0.y < $1.y }) {
            h = max(h, (low.y - nose.y) * 1.12)
        } else if let neck = points[.neck], let root = points[.root] {
            h = max(h, (root.y - neck.y) * 3.2)
        }
        height = max(h, 0.08)
    }

    init?(observation: VNHumanBodyPoseObservation, minConfidence: Float = 0.3) {
        guard let all = try? observation.recognizedPoints(.all) else { return nil }
        var pts: [Joint: CGPoint] = [:]
        for j in Joint.allCases {
            if let p = all[j.visionName], p.confidence >= minConfidence {
                pts[j] = CGPoint(x: p.location.x, y: 1 - p.location.y)
            }
        }
        guard pts.count >= 4 else { return nil }
        self.init(points: pts)
    }

    subscript(_ j: Joint) -> CGPoint? { points[j] }

    var isFullEnough: Bool { points.count >= 6 }

    var shoulderMid: CGPoint? {
        if let l = points[.leftShoulder], let r = points[.rightShoulder] { return CGPoint(x: (l.x + r.x) / 2, y: (l.y + r.y) / 2) }
        return points[.neck]
    }

    var hipMid: CGPoint? {
        if let l = points[.leftHip], let r = points[.rightHip] { return CGPoint(x: (l.x + r.x) / 2, y: (l.y + r.y) / 2) }
        return points[.root]
    }

    var head: CGPoint? { points[.nose] ?? points[.leftEye] ?? points[.rightEye] ?? points[.neck] }

    var hasFeet: Bool { points[.leftAnkle] != nil || points[.rightAnkle] != nil }

    var footY: CGFloat? { [points[.leftAnkle], points[.rightAnkle]].compactMap { $0?.y }.max() }
}

// MARK: - Body parts used for scoring

enum BodyPart: CaseIterable, Hashable {
    case head, neck, leftShoulder, rightShoulder, leftHip, rightHip
    case leftElbow, rightElbow, leftWrist, rightWrist, leftKnee, rightKnee, leftAnkle, rightAnkle

    var joints: [Joint] {
        switch self {
        case .head: return [.nose, .leftEye, .rightEye, .leftEar, .rightEar]
        case .neck: return [.neck]
        case .leftShoulder: return [.leftShoulder]
        case .rightShoulder: return [.rightShoulder]
        case .leftHip: return [.leftHip]
        case .rightHip: return [.rightHip]
        case .leftElbow: return [.leftElbow]
        case .rightElbow: return [.rightElbow]
        case .leftWrist: return [.leftWrist]
        case .rightWrist: return [.rightWrist]
        case .leftKnee: return [.leftKnee]
        case .rightKnee: return [.rightKnee]
        case .leftAnkle: return [.leftAnkle]
        case .rightAnkle: return [.rightAnkle]
        }
    }

    /// Points lost when this part is hit (Box Dodge baseline).
    var penalty: Int {
        switch self {
        case .head: return 3
        case .neck, .leftShoulder, .rightShoulder, .leftHip, .rightHip: return 2
        default: return 1
        }
    }

    var isLeg: Bool { [.leftKnee, .rightKnee, .leftAnkle, .rightAnkle].contains(self) }

    static func scored(upperBodyOnly: Bool) -> [BodyPart] {
        upperBodyOnly ? allCases.filter { !$0.isLeg } : allCases
    }
}

// MARK: - Players

enum PlayerPalette {
    static let colors: [Color] = [
        Color(red: 0.082, green: 0.529, blue: 0.91),
        Color(red: 0.91, green: 0.208, blue: 0.353),
        Color(red: 1.0, green: 0.76, blue: 0.10),
        Color(red: 0.122, green: 0.663, blue: 0.341),
    ]
    /// The animal that goes with each color.
    enum Buddy: String {
        case tapir = "Tapir", mousedeer = "Mousedeer", hornbill = "Hornbill", orangutan = "Orangutan"
        var face: String { "Face\(rawValue)" }
        var pal: String { "Pal\(rawValue)" }
        var title: String { rawValue }
    }
    static func buddy(_ id: Int) -> Buddy { [.tapir, .mousedeer, .hornbill, .orangutan][abs(id) % 4] }
    /// Letters on the player's color: dark on yellow, white on the rest.
    static func text(_ id: Int) -> Color { abs(id) % 4 == 2 ? Theme.ink : .white }
    static func color(_ id: Int) -> Color { colors[id % colors.count] }
}

struct Player: Identifiable {
    /// The player's slot: 0 to 3 once the players are locked (in priority order), so colors stay steady.
    /// On the "Who's playing?" screen it is a temporary number for each person in frame.
    var id: Int
    var avatar: CGImage?
    var avatarQuality: Float = -1
    /// Every round's points this match, added up, and how many rounds that is. A player's score is the average,
    /// so a perfect game is 10 in every game, whatever the number of rounds (Kelvin, 2027-01-01: "make perfect
    /// score 10 in all game modes and introduce decimals").
    var pointsSum: Points = 0
    var roundsScored = 0
    /// The last round's points (out of 10).
    var lastDelta: Points = 0
    var lives = 3
    /// Clean rounds in a row (the points screen cheers the third).
    var cleanStreak = 0
    var isReady = false
    var pose: Pose?
    var lastSeen: Double = 0
    var isAway = false
    /// Set when face recognition matched a saved profile.
    var profileID: UUID?
    var profileName: String?
    /// On the "Who's playing?" screen: the slot this player gets when the players are locked, so their
    /// color doesn't change at that moment.
    var colorSlot: Int?

    var color: Color { PlayerPalette.color(slot) }

    /// The match score so far: the average of the rounds, out of 10 with one decimal.
    var score: Points { Points.average(pointsSum, over: roundsScored) }
    /// The match score before the last round, for the points screen's shuffle into the new order.
    var scoreBefore: Points { Points.average(pointsSum - lastDelta, over: roundsScored - 1) }

    /// Starts a match.
    mutating func clearScore() {
        pointsSum = 0
        roundsScored = 0
        lastDelta = 0
        cleanStreak = 0
    }
    /// Which color and animal buddy the player has.
    var slot: Int { colorSlot ?? id }
    var name: String { profileName ?? "P\(id + 1)" }
}

// MARK: - Settings

enum CameraChoice: String, Codable, CaseIterable, Identifiable {
    case back, ultraWide, front
    var id: String { rawValue }
    var label: String {
        switch self {
        case .back: return "Back (wide)"
        case .ultraWide: return "Back (ultra wide)"
        case .front: return "Front"
        }
    }
}

/// How the phone screen turns in tabletop mode. TV mode is always landscape.
enum TabletopOrientation: String, Codable, CaseIterable, Identifiable {
    case auto, portrait, landscape
    var id: String { rawValue }
    var label: String {
        switch self {
        case .auto: return "Follow the phone"
        case .portrait: return "Portrait"
        case .landscape: return "Landscape"
        }
    }
}

struct GameSettings: Codable, Equatable {
    var camera: CameraChoice = .ultraWide
    var mirrorView = true
    /// -1 = automatic, otherwise a fixed rotation in degrees (0, 90, 180, 270).
    var cameraRotation = -1
    /// Players appear inside the game's world instead of their own room (Kelvin, 2026-12-30: "Make the game world a
    /// setting so I can switch"). Costs extra camera work, so the cutout is only made while this is on.
    var gameWorld = false
    /// Phone on a table, game on the phone's own (front) screen, back wide camera, upper-body scoring.
    var tabletop = false
    /// Tabletop only: portrait, landscape, or follow how the phone is held.
    var tabletopOrientation: TabletopOrientation = .auto
    var announcer = true
    var upperBodyOnly = false
    var tvDelay: Double = 0.4
    var roundsPerMatch = 6
    /// Seconds the main player holds their hand on a choice to pick it (staging and results screens). Typed in
    /// on the phone, to a tenth of a second.
    var pointerHold: Double = 3
    /// Shorter than a second, a hand passing over a tile would pick it.
    static let holdRange: ClosedRange<Double> = 1...10

    /// "3", "1.5": seconds without a trailing ".0".
    static func secondsText(_ v: Double) -> String {
        let tenths = (v * 10).rounded()
        return tenths.truncatingRemainder(dividingBy: 10) == 0 ? String(Int(tenths / 10)) : String(format: "%.1f", tenths / 10)
    }

    private static let key = "JomSnap.settings.v6"

    static func load() -> GameSettings {
        guard let data = UserDefaults.standard.data(forKey: key),
              let s = try? JSONDecoder().decode(GameSettings.self, from: data) else { return GameSettings() }
        return s
    }

    func save() {
        if let data = try? JSONEncoder().encode(self) { UserDefaults.standard.set(data, forKey: Self.key) }
    }
}

extension GameSettings {
    /// Reads saved settings one field at a time: a field added in a later version (or one that can't be read)
    /// falls back to its default instead of resetting every setting.
    init(from decoder: Decoder) throws {
        self.init()
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func read<T: Decodable>(_ key: CodingKeys, _ value: inout T) {
            if let v = try? c.decodeIfPresent(T.self, forKey: key) { value = v }
        }
        read(.camera, &camera)
        read(.mirrorView, &mirrorView)
        read(.cameraRotation, &cameraRotation)
        read(.gameWorld, &gameWorld)
        read(.tabletop, &tabletop)
        read(.tabletopOrientation, &tabletopOrientation)
        read(.announcer, &announcer)
        read(.upperBodyOnly, &upperBodyOnly)
        read(.tvDelay, &tvDelay)
        read(.roundsPerMatch, &roundsPerMatch)
        read(.pointerHold, &pointerHold)
    }
}

// MARK: - Shapes drawn on screen

/// A thick line segment with round ends (a capsule); a == b makes a circle.
struct Seg {
    var a: CGPoint
    var b: CGPoint
    var r: CGFloat

    func distance(to p: CGPoint) -> CGFloat {
        let dx = b.x - a.x, dy = b.y - a.y
        let len2 = dx * dx + dy * dy
        var t: CGFloat = 0
        if len2 > 0 { t = max(0, min(1, ((p.x - a.x) * dx + (p.y - a.y) * dy) / len2)) }
        let cx = a.x + t * dx, cy = a.y + t * dy
        return hypot(p.x - cx, p.y - cy)
    }

    func contains(_ p: CGPoint, tolerance: CGFloat = 1.0) -> Bool { distance(to: p) <= r * tolerance }

    /// Distance in camera-height units: x is stretched by the image aspect (width / height),
    /// so round shapes stay round on wide and tall screens. `r` is in the same units.
    func distance(to p: CGPoint, aspect: CGFloat) -> CGFloat {
        let a2 = CGPoint(x: a.x * aspect, y: a.y), b2 = CGPoint(x: b.x * aspect, y: b.y)
        return Seg(a: a2, b: b2, r: r).distance(to: CGPoint(x: p.x * aspect, y: p.y))
    }

    func contains(_ p: CGPoint, aspect: CGFloat, tolerance: CGFloat = 1.0) -> Bool {
        distance(to: p, aspect: aspect) <= r * tolerance
    }

    func scaled(about c: CGPoint, by s: CGFloat) -> Seg {
        Seg(a: CGPoint(x: c.x + (a.x - c.x) * s, y: c.y + (a.y - c.y) * s),
            b: CGPoint(x: c.x + (b.x - c.x) * s, y: c.y + (b.y - c.y) * s),
            r: r * s)
    }
}

enum DrawItem {
    // Positions are normalized to the camera image; sizes (r, radius, size) are in camera-height units.
    case box(CGRect, solid: Bool, alpha: Double, look: BoxLook)
    case goodie(center: CGPoint, radius: CGFloat, solid: Bool, collected: Bool)
    case facePrompt(Int, live: Bool)
    /// Statue Tag: one watcher (0...4, a StatueWatcher), how far it has turned to face the players (0 = its back,
    /// 1 = facing them, negative while it turns back again), which of the `count` watchers it is (they stand in a
    /// row along the top), and from stage 7 the pose to freeze in (on the first watcher's item only).
    case watcher(look: Int, facing: Double, slot: Int, count: Int, card: [Joint: CGPoint], label: String)
    /// Hole in the Wall: a wall with body-shaped holes, one per player. `owners` holds each hole's player slot
    /// (-1 = nobody), so the hole is outlined in that player's color. `approach` 0...1 grows the wall toward the
    /// players; `look` is the world (brick, wood, ice, stone, metal).
    case wall(holes: [[Seg]], owners: [Int], approach: Double, solid: Bool, look: Int)
    /// "Don't touch!": a red glow, a ring and a crossed-out hand around something to stay away from (drawn under it).
    case avoid(center: CGPoint, size: CGFloat)
    /// Laser Grid: one laser; `hue` is the world's laser color. Until the snap only its two emitters and a dotted
    /// line show (faint while a blinking laser is off, `armed` false); `fire` = the beam shoots (the snapshot).
    case laser(Seg, armed: Bool, fire: Bool, hue: Int)
    /// Paint Splat: a falling paint ball for team 0 or 1, or -1 for black ink.
    case blob(center: CGPoint, radius: CGFloat, team: Int, popped: Bool, ghost: Bool)
    /// Paint Splat: the color a player pops, over their head.
    case badge(center: CGPoint, radius: CGFloat, team: Int)
    /// Hot Potato: the hot item (a HotItem) and how much of its fuse is left (1 = full).
    case bomb(center: CGPoint, radius: CGFloat, fuse: Double, landed: Bool, look: Int)
    /// Mirror Me: the pose to copy, as joint points inside a unit square (empty = hidden, copy from memory).
    case mirrorTarget(points: [Joint: CGPoint], color: Int, live: Bool, label: String)
    /// Team Shape: tokens to cover; `covered` is filled in after judging. `token` is the picture.
    case shapeTarget(dots: [CGPoint], covered: [Bool], radius: CGFloat, solid: Bool, label: String, token: String)
    /// Rhythm Dodge and Boss Battle: a zone that slams down (`warn` = still a warning). Rhythm Dodge drops a
    /// stack of `crate` pictures; Boss Battle's slams (no crate) are the boss's energy blasts.
    case slam(CGRect, warn: Bool, alpha: Double, crate: String?)
    /// Rhythm Dodge: beat counter and combo.
    case beatMeter(beat: Int, total: Int, combo: Int)
    /// Boss Battle: the boss, its health (0...1) and which boss of the match it is. `charge` 0...1 is how far it
    /// has charged up its lightning (sparks and glow grow towards the snap).
    case boss(center: CGPoint, size: CGFloat, hp: Double, level: Int, hurt: Bool, charge: Double, sprite: String)
    /// Boss Battle: a target to punch.
    case weakPoint(center: CGPoint, radius: CGFloat, hit: Bool, solid: Bool)
    /// Rubber Band Jump: the band at height y, the knot sweeping along it, and whether to jump (low) or duck (high).
    case band(y: CGFloat, knotX: CGFloat, low: Bool, solid: Bool, look: Int)
    /// A picture from the asset catalog (one of our 3D models), `size` wide and tall, turned by `angle` degrees.
    case sprite(name: String, center: CGPoint, size: CGFloat, alpha: Double, angle: Double)
    /// Points or a word popping up ("+2", "SAVE!"): green when good, red when not. `size` is the text height.
    case popText(center: CGPoint, text: String, good: Bool, size: CGFloat)
    /// Super Save: where a ball will land, in the keeper's color.
    case target(center: CGPoint, radius: CGFloat, color: Int, solid: Bool)
    /// Pop-Up Pals: a pal in its hole. `rise` 0...1 is how far it is out; state 0 = up, 1 = bopped, 2 = bopped a spiky one.
    case pal(center: CGPoint, radius: CGFloat, sprite: String, rise: Double, state: Int)
    /// Tug of War: the rope, the teams and the next call.
    case tug(TugState)
}

// MARK: - Round results and snapshots

struct RoundResult {
    /// The round's points as the game judged them; the engine keeps them inside 0...10 as `total`.
    var delta: Points = 0
    var total: Points = 0
    var hitPoints: [CGPoint] = []
    var goodPoints: [CGPoint] = []
    var note = ""
    var clean = false
    var streakEligible = false
    var lostLife = false
    /// The round line by line for the points screen. They add up to `total` once the engine has added the
    /// 0-to-10 limit (GameEngine.finishJudging).
    var lines: [ScoreLine] = []
}

/// Points with one decimal, kept as whole tenths so the points screen's lines always add up exactly to the round's
/// points (Kelvin, 2027-01-01: "make perfect score 10 in all game modes and introduce decimals"). Every round, and
/// every player's score for a whole game, is out of 10. A whole-number literal still reads as points: `2` is 2.0.
/// (No `*` and no decimal literals on purpose: more ways to read an everyday sum make Xcode's type checker slow.)
struct Points: Hashable, Comparable, ExpressibleByIntegerLiteral {
    private(set) var tenths: Int

    init(tenths: Int) { self.tenths = tenths }
    init(integerLiteral value: Int) { tenths = value * 10 }
    /// Whole points.
    init(_ value: Int) { tenths = value * 10 }
    /// Rounded to the nearest tenth.
    init(_ value: Double) { tenths = value.isFinite ? Int((value * 10).rounded()) : 0 }
    init(_ value: CGFloat) { self.init(Double(value)) }

    /// A perfect round, and a perfect game.
    static let perfect: Points = 10

    var value: Double { Double(tenths) / 10 }

    /// `share` (0...1) of these points, rounded to a tenth.
    func times(_ share: CGFloat) -> Points { Points(Double(tenths) * Double(share) / 10) }

    /// The average of `count` rounds that add up to `sum`, rounded to a tenth.
    static func average(_ sum: Points, over count: Int) -> Points {
        count <= 0 ? 0 : Points(tenths: Int((Double(sum.tenths) / Double(count)).rounded()))
    }

    static func + (a: Points, b: Points) -> Points { Points(tenths: a.tenths + b.tenths) }
    static func - (a: Points, b: Points) -> Points { Points(tenths: a.tenths - b.tenths) }
    static prefix func - (a: Points) -> Points { Points(tenths: -a.tenths) }
    static func += (a: inout Points, b: Points) { a.tenths += b.tenths }
    static func -= (a: inout Points, b: Points) { a.tenths -= b.tenths }
    static func < (a: Points, b: Points) -> Bool { a.tenths < b.tenths }

    /// "7.5", "10.0", "0.0": always one decimal, so every score reads the same way.
    var text: String {
        let t = abs(tenths)
        return (tenths < 0 ? "−" : "") + "\(t / 10).\(t % 10)"
    }

    /// "+2.5", "−1.0", "0.0": a line's points on the points screen.
    var signed: String { tenths > 0 ? "+" + text : text }
}

extension Sequence where Element == Points {
    var sum: Points { reduce(0, +) }
}

/// One line on the points screen: what a player touched or did in a round, and the points it added or took off
/// (Kelvin, 2026-12-11: "include what was touched and the points added or deducted").
struct ScoreLine: Hashable {
    var text: String
    var points: Points
    /// A picture of what was touched or caught (one of our 3D models in the asset catalog), if there is one.
    var art: String?
    /// Otherwise an SF Symbol.
    var symbol: String?

    init(_ text: String, _ points: Points, art: String? = nil, symbol: String? = nil) {
        self.text = text
        self.points = points
        self.art = art
        self.symbol = symbol
    }

    static func notSeen() -> ScoreLine { ScoreLine("Not seen at the snap", 0, symbol: "eye.slash.fill") }
}

extension RoundResult {
    /// A player the camera couldn't see at the snapshot.
    static var notSeen: RoundResult {
        var r = RoundResult(note: "Not seen")
        r.lines = [.notSeen()]
        return r
    }
}

struct Snapshot: Identifiable {
    let id = UUID()
    let image: CGImage
    let items: [DrawItem]
    let poses: [Int: Pose]
    let results: [Int: RoundResult]
    let title: String
    /// The line around each player's body in the photo.
    var outlines: [Int: BodyOutline] = [:]
    /// The players alone, when the game world is on.
    var cutout: PlayerCutout?
    /// The world they're in then (`WorldArt`).
    var world = "WorldDusk"
    let date = Date()
}
