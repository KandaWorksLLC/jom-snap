import SwiftUI

/// The players lifted out of their room (`PlayerCutout`), placed where they stand in a picture of `size`.
struct CutoutImage: View {
    let cutout: PlayerCutout
    let size: CGSize

    var body: some View {
        let w = cutout.area.width * size.width, h = cutout.area.height * size.height
        Image(decorative: cutout.image, scale: 1)
            .resizable()
            .frame(width: w, height: h)
            .mask(Image(decorative: cutout.mask, scale: 1).resizable().interpolation(.high).frame(width: w, height: h))
            .position(x: cutout.area.midX * size.width, y: cutout.area.midY * size.height)
            .frame(width: size.width, height: size.height)
    }
}

/// Draws shapes, skeletons and hit glows into a SwiftUI Canvas. Coordinates are normalized 0...1.
enum SceneDrawer {
    static func pt(_ p: CGPoint, _ size: CGSize) -> CGPoint { CGPoint(x: p.x * size.width, y: p.y * size.height) }

    static func rect(_ r: CGRect, _ size: CGSize) -> CGRect {
        CGRect(x: r.minX * size.width, y: r.minY * size.height, width: r.width * size.width, height: r.height * size.height)
    }

    /// The line around a player's body.
    static func drawOutline(_ loops: [[CGPoint]], color: Color, lineWidth: CGFloat, in ctx: inout GraphicsContext, size: CGSize) {
        var path = Path()
        for loop in loops where loop.count > 3 {
            // Every other point, with curves through the middles, for a smooth line.
            let pts = stride(from: 0, to: loop.count, by: 2).map { pt(loop[$0], size) }
            func mid(_ a: CGPoint, _ b: CGPoint) -> CGPoint { CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2) }
            path.move(to: mid(pts[pts.count - 1], pts[0]))
            for i in pts.indices { path.addQuadCurve(to: mid(pts[i], pts[(i + 1) % pts.count]), control: pts[i]) }
            path.closeSubpath()
        }
        func line(_ w: CGFloat) -> StrokeStyle { StrokeStyle(lineWidth: w, lineCap: .round, lineJoin: .round) }
        // A thin white edge outside, the player's color inside: it reads against any wall, shirt or world.
        ctx.stroke(path, with: .color(.white.opacity(0.85)), style: line(lineWidth * 1.6))
        ctx.stroke(path, with: .color(color), style: line(lineWidth))
    }

    /// The body line's width: thin, a third of what it was (Kelvin, 2027-01-01: "The outline is too distracting.
    /// Make it thinner"). About 3 points on a 1080p TV, with the white edge about 5.
    static func outlineWidth(_ size: CGSize) -> CGFloat { max(1.5, size.height / 320) }

    static func drawSkeleton(_ pose: Pose, color: Color, lineWidth: CGFloat, in ctx: inout GraphicsContext, size: CGSize) {
        var path = Path()
        for (a, b) in Joint.bones {
            guard let pa = pose[a], let pb = pose[b] else { continue }
            path.move(to: pt(pa, size))
            path.addLine(to: pt(pb, size))
        }
        ctx.stroke(path, with: .color(color.opacity(0.85)), style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
        for p in pose.points.values {
            let c = pt(p, size)
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - lineWidth, y: c.y - lineWidth, width: lineWidth * 2, height: lineWidth * 2)), with: .color(.white))
        }
    }

    static func drawRing(_ pose: Pose, color: Color, progress: Double, in ctx: inout GraphicsContext, size: CGSize) {
        let b = rect(pose.bounds, size).insetBy(dx: -30, dy: -30)
        let ring = Path(ellipseIn: b)
        ctx.stroke(ring, with: .color(color), lineWidth: 6)
        if progress > 0 {
            var arc = Path()
            arc.addArc(center: CGPoint(x: b.midX, y: b.midY), radius: 1, startAngle: .degrees(-90),
                       endAngle: .degrees(-90 + 360 * progress), clockwise: false)
            let scaled = arc.applying(CGAffineTransform(translationX: b.midX, y: b.midY)
                .scaledBy(x: b.width / 2, y: b.height / 2)
                .translatedBy(x: -b.midX, y: -b.midY))
            ctx.stroke(scaled, with: .color(.white), lineWidth: 12)
        }
    }

    static func drawGlows(_ points: [CGPoint], color: Color, radius: CGFloat, in ctx: inout GraphicsContext, size: CGSize) {
        guard !points.isEmpty else { return }
        ctx.drawLayer { layer in
            layer.addFilter(.shadow(color: color, radius: radius))
            for p in points {
                let c = pt(p, size)
                layer.fill(Path(ellipseIn: CGRect(x: c.x - radius, y: c.y - radius, width: radius * 2, height: radius * 2)),
                           with: .color(color.opacity(0.9)))
            }
        }
    }
}
