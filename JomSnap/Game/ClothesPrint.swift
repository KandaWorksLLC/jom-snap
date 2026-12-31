import CoreGraphics
import Foundation

/// The colors someone is wearing: their top and their legs, each as a small color chart. It tells players
/// apart from people walking past when no face can be seen (Kelvin, 2026-12-30: "Cloth tracking is a good
/// idea"). It lives in memory for the game only and is never saved.
struct ClothesPrint {
    /// Share of each color, adding up to 1. Empty when that part of the body wasn't seen.
    private(set) var top: [Float]
    private(set) var legs: [Float]

    /// 12 hues, each dark or bright, plus 4 steps from black to white.
    static let bins = 28

    init(top: [Float], legs: [Float]) {
        self.top = top
        self.legs = legs
    }

    /// Reads the clothes under a pose. `pixel` gives red, green and blue (0...1) at a spot in the picture
    /// (0...1, top-left origin). Nil when the chest isn't in view: without it there is too little to go on.
    init?(pose: Pose, aspect: CGFloat, pixel: (CGPoint) -> (r: Float, g: Float, b: Float)) {
        guard let shoulders = pose.shoulderMid else { return nil }
        let size = min(pose.height, 1.2)
        // Side-on, both shoulders sit on one line, so the strip never gets thinner than a narrow chest.
        let least = size * 0.05 / aspect
        var half = least
        if let l = pose[.leftShoulder], let r = pose[.rightShoulder] { half = max(least, abs(l.x - r.x) * 0.38) }
        let hips = pose.hipMid ?? CGPoint(x: shoulders.x, y: shoulders.y + size * 0.28)
        guard hips.y - shoulders.y > size * 0.08 else { return nil }

        var chart = [Float](repeating: 0, count: Self.bins)
        var seen = 0
        for row in 0..<10 {
            // From just under the collar to just above the belt.
            let t = 0.14 + 0.74 * CGFloat(row) / 9
            let cx = shoulders.x + (hips.x - shoulders.x) * t, cy = shoulders.y + (hips.y - shoulders.y) * t
            for col in 0..<9 {
                let p = CGPoint(x: cx + half * (CGFloat(col) / 4 - 1), y: cy)
                guard p.x >= 0, p.x < 1, p.y >= 0, p.y < 1 else { continue }
                Self.add(pixel(p), to: &chart)
                seen += 1
            }
        }
        guard seen >= 30 else { return nil }
        top = Self.shares(chart)

        chart = [Float](repeating: 0, count: Self.bins)
        seen = 0
        for (h, k) in [(Joint.leftHip, Joint.leftKnee), (.rightHip, .rightKnee)] {
            guard let a = pose[h], let b = pose[k] else { continue }
            for row in 0..<10 {
                let t = 0.2 + 0.7 * CGFloat(row) / 9
                for col in -1...1 {
                    let p = CGPoint(x: a.x + (b.x - a.x) * t + CGFloat(col) * size * 0.012 / aspect, y: a.y + (b.y - a.y) * t)
                    guard p.x >= 0, p.x < 1, p.y >= 0, p.y < 1 else { continue }
                    Self.add(pixel(p), to: &chart)
                    seen += 1
                }
            }
        }
        legs = seen >= 20 ? Self.shares(chart) : []
    }

    /// How alike two people's clothes are: 1 is the same colors, 0 is nothing in common.
    func similarity(_ o: ClothesPrint) -> Float {
        let t = Self.overlap(top, o.top)
        guard !legs.isEmpty, !o.legs.isEmpty else { return t }
        // Multiplied, not added: the same jeans under a different shirt is a different person.
        return pow(t, 0.65) * pow(Self.overlap(legs, o.legs), 0.35)
    }

    /// Moves a little towards a newer look, so slow changes of light don't add up.
    mutating func learn(_ o: ClothesPrint, rate: Float) {
        func mix(_ a: [Float], _ b: [Float]) -> [Float] {
            if a.isEmpty { return b }
            if b.isEmpty { return a }
            return zip(a, b).map { $0 + ($1 - $0) * rate }
        }
        top = mix(top, o.top)
        legs = mix(legs, o.legs)
    }

    private static func overlap(_ a: [Float], _ b: [Float]) -> Float {
        var s: Float = 0
        for i in 0..<min(a.count, b.count) { s += (a[i] * b[i]).squareRoot() }
        return min(1, s)
    }

    private static func shares(_ chart: [Float]) -> [Float] {
        let sum = max(chart.reduce(0, +), 0.0001)
        return chart.map { $0 / sum }
    }

    /// Spreads one pixel over the nearest colors, so a small change of light moves it a little, not a whole step.
    private static func add(_ c: (r: Float, g: Float, b: Float), to chart: inout [Float]) {
        let hi = max(c.r, c.g, c.b), lo = min(c.r, c.g, c.b)
        let sat = hi > 0 ? (hi - lo) / hi : 0
        // Very dark pixels have no color worth trusting: camera noise decides their hue.
        let colorful = min(1, max(0, (sat - 0.15) / 0.2)) * min(1, max(0, (hi - 0.1) / 0.12))
        if colorful > 0 {
            let d = hi - lo
            var h: Float
            if hi == c.r { h = (c.g - c.b) / d } else if hi == c.g { h = 2 + (c.b - c.r) / d } else { h = 4 + (c.r - c.g) / d }
            if h < 0 { h += 6 }
            let pos = h * 2
            let i = Int(pos) % 12, f = pos - Float(Int(pos))
            let bright = min(1, max(0, (hi - 0.3) / 0.35))
            chart[i] += colorful * (1 - f) * (1 - bright)
            chart[(i + 1) % 12] += colorful * f * (1 - bright)
            chart[12 + i] += colorful * (1 - f) * bright
            chart[12 + (i + 1) % 12] += colorful * f * bright
        }
        let gray = 1 - colorful
        if gray > 0 {
            let pos = min(2.999, hi * 3)
            let i = Int(pos), f = pos - Float(i)
            chart[24 + i] += gray * (1 - f)
            chart[25 + i] += gray * f
        }
    }
}
