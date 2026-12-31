import SwiftUI

/// "Which one is Mia?": a still from the camera on the host's phone. Tapping someone in it puts the player back on
/// that body. For when clothes and faces don't find a lost player, or the game follows the wrong person.
struct FixPlayerPanel: View {
    @ObservedObject var engine: GameEngine
    let playerID: Int
    let done: () -> Void
    @State private var still: GameEngine.WhoStill?
    /// The tapped person had left the picture.
    @State private var gone = false

    private var player: Player? { engine.players.first { $0.id == playerID } }

    var body: some View {
        VStack(spacing: 16) {
            if let player { BuddyView(slot: player.slot, size: 84, border: false) }
            Text("Which one is \(player?.name ?? "this player")?")
                .font(Theme.font(25, .black)).foregroundStyle(Theme.ink)
                .multilineTextAlignment(.center)
            Text(hint)
                .font(Theme.font(16)).foregroundStyle(Theme.soft)
                .multilineTextAlignment(.center)
            if let still { picture(still) }
            ThemeButton(title: "New picture", symbol: "camera.fill") {
                gone = false
                still = engine.whoStill()
            }
        }
        .onAppear { if still == nil { still = engine.whoStill() } }
        // Opened before the camera had a picture.
        .onChange(of: engine.liveFrame != nil && engine.playersLocked) { _, ready in if ready, still == nil { still = engine.whoStill() } }
    }

    private var hint: String {
        guard let still else { return "The camera isn’t showing anything yet." }
        if gone { return "That person moved out of view. Tap them in this new picture." }
        return still.bodies.isEmpty ? "Nobody is in view. Step in front of the camera, then take a new picture."
            : "Tap them in the picture. The game keeps going."
    }

    private func picture(_ still: GameEngine.WhoStill) -> some View {
        Image(decorative: still.image, scale: 1)
            .resizable().interpolation(.high)
            .aspectRatio(CGFloat(still.image.width) / CGFloat(still.image.height), contentMode: .fit)
            .overlay {
                GeometryReader { geo in
                    ForEach(still.bodies) { b in frame(b, geo.size) }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .padding(8)
            .panel(radius: 32, depth: 5)
    }

    private func frame(_ b: GameEngine.WhoStill.Body, _ size: CGSize) -> some View {
        let who = engine.players.first { $0.id == b.player }
        // At least a fingertip wide, for people far from the camera.
        let w = max(44, b.box.width * size.width), h = max(44, b.box.height * size.height)
        return Button { choose(b) } label: {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill((who?.color ?? .white).opacity(0.18))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(who?.color ?? .white, lineWidth: 5))
                .overlay(alignment: .top) {
                    if let who {
                        Text(who.name)
                            .font(Theme.font(15, .black)).foregroundStyle(PlayerPalette.text(who.slot))
                            .lineLimit(1).fixedSize()
                            .padding(.horizontal, 8).padding(.vertical, 3)
                            .background(Capsule().fill(who.color))
                            .padding(.top, 6)
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(PressButtonStyle())
        .accessibilityLabel(who?.name ?? "Someone who isn’t playing")
        .frame(width: w, height: h)
        .position(x: b.box.midX * size.width, y: b.box.midY * size.height)
    }

    private func choose(_ b: GameEngine.WhoStill.Body) {
        if engine.place(player: playerID, on: b) {
            done()
        } else {
            gone = true
            still = engine.whoStill()
        }
    }
}
