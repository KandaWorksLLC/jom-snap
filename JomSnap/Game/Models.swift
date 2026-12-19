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
        Color(red: 0.0, green: 0.82, blue: 1.0),
        Color(red: 1.0, green: 0.27, blue: 0.78),
        Color(red: 0.55, green: 1.0, blue: 0.22),
        Color(red: 1.0, green: 0.62, blue: 0.1),
    ]
    static func color(_ id: Int) -> Color { colors[id % colors.count] }
}

struct Player: Identifiable {
    let id: Int
    var avatar: CGImage?
    var avatarQuality: Float = -1
    var score = 0
    var lastDelta = 0
    var lives = 3
    var cleanStreak = 0
    var doubleBonusNext = false
    var isReady = false
    var pose: Pose?
    var lastSeen: Double = 0
    var isAway = false

    var color: Color { PlayerPalette.color(id) }
    var name: String { "P\(id + 1)" }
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

struct GameSettings: Codable, Equatable {
    var camera: CameraChoice = .back
    var mirrorView = true
    /// -1 = automatic, otherwise a fixed rotation in degrees (0, 90, 180, 270).
    var cameraRotation = -1
    /// Phone on a table, game on the phone's own (front) screen, back wide camera, upper-body scoring.
    var tabletop = false
    var announcer = true
    var upperBodyOnly = false
    var tvDelay: Double = 0.4
    var roundsPerMatch = 6

    private static let key = "JomSnap.settings.v5"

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
    enum CodingKeys: String, CodingKey {
        case camera, mirrorView, cameraRotation, tabletop, announcer, upperBodyOnly, tvDelay, roundsPerMatch
    }

    /// Per-field decoding with defaults, so adding/removing a field in a future version
    /// (or sideloading an older build over newer settings) keeps the rest intact.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = GameSettings()
        camera = try c.decodeIfPresent(CameraChoice.self, forKey: .camera) ?? d.camera
        mirrorView = try c.decodeIfPresent(Bool.self, forKey: .mirrorView) ?? d.mirrorView
        cameraRotation = try c.decodeIfPresent(Int.self, forKey: .cameraRotation) ?? d.cameraRotation
        tabletop = try c.decodeIfPresent(Bool.self, forKey: .tabletop) ?? d.tabletop
        announcer = try c.decodeIfPresent(Bool.self, forKey: .announcer) ?? d.announcer
        upperBodyOnly = try c.decodeIfPresent(Bool.self, forKey: .upperBodyOnly) ?? d.upperBodyOnly
        tvDelay = try c.decodeIfPresent(Double.self, forKey: .tvDelay) ?? d.tvDelay
        roundsPerMatch = try c.decodeIfPresent(Int.self, forKey: .roundsPerMatch) ?? d.roundsPerMatch
        // Never trust persisted values blindly.
        if ![-1, 0, 90, 180, 270].contains(cameraRotation) { cameraRotation = -1 }
        tvDelay = min(max(tvDelay, 0), 1.5)
        roundsPerMatch = min(max(roundsPerMatch, 3), 10)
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

    func scaled(about c: CGPoint, by s: CGFloat) -> Seg {
        Seg(a: CGPoint(x: c.x + (a.x - c.x) * s, y: c.y + (a.y - c.y) * s),
            b: CGPoint(x: c.x + (b.x - c.x) * s, y: c.y + (b.y - c.y) * s),
            r: r * s)
    }
}

enum DrawItem {
    case box(CGRect, solid: Bool, alpha: Double, look: BoxLook)
    case goodie(center: CGPoint, radius: CGFloat, solid: Bool, collected: Bool)
    case light(green: Bool)
    case facePrompt(Int, live: Bool)
}

// MARK: - Round results and snapshots

struct RoundResult {
    var delta = 0
    var bonus = 0
    var total = 0
    var hitPoints: [CGPoint] = []
    var goodPoints: [CGPoint] = []
    var note = ""
    var clean = false
    var streakEligible = false
    var lostLife = false
}

struct Snapshot: Identifiable {
    let id = UUID()
    let image: CGImage
    let items: [DrawItem]
    let poses: [Int: Pose]
    let results: [Int: RoundResult]
    let title: String
    let date = Date()
}
