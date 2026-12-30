import SwiftUI

// The night market itself: full-screen pictures behind the menus, and the empty worlds players stand in when the
// game world is on. All of them are our own 3D scenes (tools/art/nightmarket).

enum WorldArt {
    /// The place a round is played in. Every two stages the market moves on to another time of day.
    static func world(_ stage: GameStage, portrait: Bool) -> String {
        if portrait { return "WorldTall" }
        switch stage.kind {
        case .tugOfWar: return "WorldMud"
        case .statueTag: return "WorldDance"
        default: return ["WorldDusk", "WorldDawn", "WorldNight", "WorldDusk", "WorldNight"][max(0, min(4, stage.world))]
        }
    }

    static let title = "SceneTitle", titleTall = "SceneTitleTall", howTo = "SceneHowTo", podium = "ScenePodium"
}

extension ModeKind {
    /// The big picture behind the game picker and the stages while this game is chosen.
    var hero: String { art.replacingOccurrences(of: "Tile", with: "Hero") }
}

/// A picture that fills `size`, cropped at the edges.
struct Backdrop: View {
    let name: String
    let size: CGSize

    var body: some View {
        Image(name)
            .resizable()
            .interpolation(.high)
            .scaledToFill()
            .frame(width: size.width, height: size.height)
            .clipped()
            .allowsHitTesting(false)
    }
}

/// The camera picture, or, with the game world on, the players lifted out of their room and into the night market.
/// Without a cutout (the setting is off, the phone is too hot, nobody in view) it's the real room.
struct PlayScene: View {
    let image: CGImage
    let cutout: PlayerCutout?
    let world: String
    let size: CGSize

    var body: some View {
        ZStack {
            if let cutout {
                Backdrop(name: world, size: size)
                CutoutImage(cutout: cutout, size: size)
            } else {
                Image(decorative: image, scale: 1)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: size.width, height: size.height)
                    .clipped()
            }
        }
        .frame(width: size.width, height: size.height)
    }
}

/// A small live picture of the players on screens that show a scene instead of the room, so everyone can see they
/// are in view and which hand is steering.
struct MirrorView: View {
    @ObservedObject var engine: GameEngine
    let height: CGFloat

    var body: some View {
        if let frame = engine.liveFrame {
            let width = height * min(1.78, max(0.56, engine.frameAspect))
            Image(decorative: frame, scale: 1)
                .resizable()
                .scaledToFill()
                .frame(width: width, height: height)
                .clipShape(RoundedRectangle(cornerRadius: height * 0.17, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: height * 0.17, style: .continuous).strokeBorder(Color.white, lineWidth: max(3, height * 0.035)))
        }
    }
}

/// A round's photo cut to one player, on white like an instant print. The winner screen stands them on the podium.
struct PlayerPrint: View {
    let snapshot: Snapshot
    let id: Int
    let width: CGFloat

    /// The part of the photo around this player, in the photo's own 0...1 coordinates.
    private var crop: CGRect {
        guard let b = snapshot.poses[id]?.bounds, b.width > 0.01 else { return CGRect(x: 0, y: 0, width: 1, height: 1) }
        let aspect = CGFloat(snapshot.image.width) / CGFloat(max(1, snapshot.image.height))
        let h = min(1, max(b.height * 1.3, b.width * aspect * 1.15))
        let w = min(1, h / aspect)
        return CGRect(x: min(max(0, b.midX - w / 2), 1 - w), y: min(max(0, b.midY - h * 0.54), 1 - h), width: w, height: h)
    }

    var body: some View {
        let c = crop
        let side = width * 0.86
        let full = CGSize(width: side / c.width, height: side / c.height)
        PlayScene(image: snapshot.image, cutout: snapshot.cutout, world: snapshot.world, size: full)
            .offset(x: -c.minX * full.width, y: -c.minY * full.height)
            .frame(width: side, height: side, alignment: .topLeading)
            .clipped()
            .padding(.horizontal, width * 0.07)
            .padding(.top, width * 0.07)
            .padding(.bottom, width * 0.17)
            .background(RoundedRectangle(cornerRadius: width * 0.03).fill(Color.white))
            .shadow(color: Theme.ink.opacity(0.35), radius: width * 0.05, x: 0, y: width * 0.03)
    }
}
