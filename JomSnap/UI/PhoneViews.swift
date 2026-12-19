import SwiftUI

/// The phone screen. With a TV connected the phone shows host controls; without one it shows the game.
struct PhoneRootView: View {
    @ObservedObject var engine: GameEngine
    @State private var showPanel = false
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        Group {
            if engine.tvConnected && !engine.settings.tabletop {
                // The TV shows the game. Keep the phone dark (saves battery and heat); tap to show host controls.
                ZStack {
                    Color.black.ignoresSafeArea()
                    if showPanel {
                        NavigationStack {
                            HostPanel(engine: engine)
                                .toolbar {
                                    ToolbarItem(placement: .confirmationAction) { Button("Hide") { showPanel = false } }
                                }
                        }
                        .preferredColorScheme(.dark)
                    } else {
                        VStack(spacing: 8) {
                            Image(systemName: "tv").font(.system(size: 28))
                            Text("Playing on TV · tap for controls").font(.footnote)
                        }
                        .foregroundStyle(Color.white.opacity(0.18))
                    }
                }
                .contentShape(Rectangle())
                .onTapGesture { if !showPanel { showPanel = true } }
                .onAppear { ScreenDimmer.dim() }
                .onDisappear { ScreenDimmer.restore() }
                .onChange(of: showPanel) { _, shown in shown ? ScreenDimmer.restore() : ScreenDimmer.dim() }
            } else {
                ZStack(alignment: .topTrailing) {
                    GameScreenView(engine: engine, isTV: false, boost: engine.settings.tabletop ? 1.25 : 1)
                    Button {
                        showPanel = true
                    } label: {
                        Image(systemName: "slider.horizontal.3")
                            .font(.system(size: 20, weight: .bold))
                            .foregroundStyle(.white)
                            .padding(12)
                            .background(Circle().fill(Color.black.opacity(0.5)))
                    }
                    .padding(.top, 14)
                    .padding(.trailing, 24)
                }
                .sheet(isPresented: $showPanel) {
                    NavigationStack {
                        HostPanel(engine: engine)
                            .toolbar {
                                ToolbarItem(placement: .confirmationAction) { Button("Done") { showPanel = false } }
                            }
                    }
                }
            }
        }
        .persistentSystemOverlays(.hidden)
        .onChange(of: scenePhase) { _, phase in
            // Brightness is device-global: never leave the phone dimmed outside the app.
            if phase != .active {
                ScreenDimmer.restore()
            } else if engine.tvConnected && !engine.settings.tabletop && !showPanel {
                ScreenDimmer.dim()
            }
        }
    }
}

/// Turns the phone's brightness down while the TV is showing the game, and back up afterwards.
enum ScreenDimmer {
    private static var saved: CGFloat?

    static func dim() {
        guard saved == nil, let screen = phoneScreen else { return }
        saved = screen.brightness
        screen.brightness = 0.02
    }

    static func restore() {
        guard let b = saved, let screen = phoneScreen else { return }
        screen.brightness = b
        saved = nil
    }

    private static var phoneScreen: UIScreen? {
        UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
            .first { $0.session.role == .windowApplication }?.screen
    }
}

/// Tap controls for the host: a fallback for setup and accessibility.
struct HostPanel: View {
    @ObservedObject var engine: GameEngine

    var body: some View {
        Form {
            Section("Game") {
                Text(statusText).font(.subheadline).foregroundStyle(.secondary)
                switch engine.phase {
                case .setup:
                    Button("Start with \(engine.players.count) player\(engine.players.count == 1 ? "" : "s")") { engine.lockPlayers() }
                        .disabled(engine.players.isEmpty)
                case .menu:
                    ForEach(BoxStage.allCases) { stage in
                        Button {
                            engine.pick(stage: stage)
                        } label: {
                            Label("Dodge & Grab \(stage.number): \(stage.title) " + String(repeating: "★", count: engine.stageStars[stage.rawValue] ?? 0),
                                  systemImage: ModeKind.boxDodge.symbol)
                        }
                    }
                    ForEach(ModeKind.allCases.filter { $0 != .boxDodge }) { kind in
                        Button {
                            engine.startMatch(kind)
                        } label: {
                            Label("Play \(kind.title)", systemImage: kind.symbol)
                        }
                    }
                case .results:
                    Button("Play again") { engine.startMatch() }
                    if engine.mode.kind == .boxDodge, let next = engine.nextStage {
                        Button("Next stage: \(next.title)") { engine.pick(stage: next) }
                    }
                    Button("Game menu") { engine.openMenu() }
                    Button("New players") { engine.redoSetup() }
                case .needsCamera:
                    Button("Open Settings") {
                        if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                    }
                default:
                    Button(engine.isPaused ? "Resume" : "Pause") { engine.togglePause() }
                    Button("Skip ahead") { engine.skip() }
                    Button("End match", role: .destructive) { engine.endMatch() }
                }
                if engine.phase != .setup && engine.phase != .results {
                    Button("New players") { engine.redoSetup() }
                }
            }

            Section("Snapshots") {
                NavigationLink("Snapshot gallery (\(engine.snapshots.count))") { GalleryView(engine: engine) }
            }

            Section {
                Label(engine.settings.tabletop ? "Tabletop mode" : "TV mode",
                      systemImage: engine.settings.tabletop ? "iphone.gen3" : "tv")
            } footer: {
                Text(engine.settings.tabletop
                     ? "No TV connected: the game plays on this screen with the back wide camera, upper body and faces. Turn on AirPlay Screen Mirroring to switch to TV mode."
                     : "AirPlay is on: the TV shows the game and players use their whole body. Turn AirPlay off to switch to tabletop mode.")
            }

            Section("Settings") {
                Picker("Camera", selection: $engine.settings.camera) {
                    ForEach(CameraChoice.allCases) { Text($0.label).tag($0) }
                }
                Toggle("Mirror view", isOn: $engine.settings.mirrorView)
                Picker("Camera rotation", selection: $engine.settings.cameraRotation) {
                    Text("Auto").tag(-1)
                    Text("0°").tag(0)
                    Text("90°").tag(90)
                    Text("180°").tag(180)
                    Text("270°").tag(270)
                }
                Stepper("Rounds per match: \(engine.settings.roundsPerMatch)", value: $engine.settings.roundsPerMatch, in: 3...10)
                VStack(alignment: .leading) {
                    Text("TV delay: \(engine.settings.tvDelay, specifier: "%.1f") s")
                    Slider(value: $engine.settings.tvDelay, in: 0...1.5, step: 0.1)
                }
                Toggle("Upper body only (small rooms)", isOn: $engine.settings.upperBodyOnly)
                Toggle("Announcer voice", isOn: $engine.settings.announcer)
            }

            Section {
                Text("Gestures: raise both hands to lock in or open the game menu. In the menu, raise a hand to point and hold still to pick. Both hands on your head for 1 s pauses. A T-pose for 1 s skips ahead.")
                Text("Privacy: all camera processing stays on this iPhone. Face avatars are kept only while the app is open. Snapshots are saved only when you tap Save.")
            }
            .font(.footnote)
            .foregroundStyle(.secondary)
        }
        .navigationTitle("Jom Snap!")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var statusText: String {
        switch engine.phase {
        case .needsCamera: return "Camera access is off."
        case .setup: return "\(engine.players.count) player(s) in frame. Each raises both hands to lock in."
        case .results: return "Match over."
        case .menu: return "Pick a game: point with a raised hand and hold, or tap below."
        default: return "Round \(engine.round + 1) of \(engine.totalRounds)"
        }
    }
}

struct GalleryView: View {
    @ObservedObject var engine: GameEngine
    @State private var selecting = false
    @State private var selected = Set<UUID>()
    @State private var confirmDelete = false

    var body: some View {
        ScrollView {
            if engine.snapshots.isEmpty {
                Text("No snapshots yet.").foregroundStyle(.secondary).padding(.top, 40)
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 12)], spacing: 12) {
                ForEach(engine.snapshots.reversed()) { s in
                    if selecting {
                        Button {
                            if selected.contains(s.id) { selected.remove(s.id) } else { selected.insert(s.id) }
                        } label: {
                            card(s)
                                .overlay(alignment: .topTrailing) {
                                    Image(systemName: selected.contains(s.id) ? "checkmark.circle.fill" : "circle")
                                        .font(.title)
                                        .foregroundStyle(selected.contains(s.id) ? Color.accentColor : Color.white)
                                        .shadow(radius: 3)
                                        .padding(8)
                                }
                                .opacity(selected.isEmpty || selected.contains(s.id) ? 1 : 0.6)
                        }
                        .buttonStyle(.plain)
                    } else {
                        NavigationLink {
                            SnapshotDetail(engine: engine, snapshot: s)
                        } label: {
                            card(s)
                        }
                    }
                }
            }
            .padding()
        }
        .navigationTitle(selecting ? "\(selected.count) selected" : "Snapshots")
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                if selecting {
                    Button(selected.count == engine.snapshots.count ? "Select None" : "Select All") {
                        if selected.count == engine.snapshots.count { selected = [] } else { selected = Set(engine.snapshots.map(\.id)) }
                    }
                    Button(role: .destructive) {
                        confirmDelete = true
                    } label: {
                        Label("Delete", systemImage: "trash")
                    }
                    .disabled(selected.isEmpty)
                    Button("Done") {
                        selecting = false
                        selected = []
                    }
                } else {
                    Button("Select") { selecting = true }
                        .disabled(engine.snapshots.isEmpty)
                }
            }
        }
        .confirmationDialog("Delete \(selected.count) snapshot\(selected.count == 1 ? "" : "s")?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                engine.deleteSnapshots(selected)
                selected = []
                selecting = false
            }
            Button("Cancel", role: .cancel) {}
        }
    }

    private func card(_ s: Snapshot) -> some View {
        SnapshotCard(snapshot: s, players: engine.players, settings: engine.settings)
            .clipShape(RoundedRectangle(cornerRadius: 10))
    }
}

struct SnapshotDetail: View {
    @ObservedObject var engine: GameEngine
    let snapshot: Snapshot
    @State private var confirmSave = false
    @State private var status: String?
    @State private var rendered: UIImage?
    @State private var confirmDelete = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                SnapshotCard(snapshot: snapshot, players: engine.players, settings: engine.settings)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                HStack {
                    Button {
                        confirmSave = true
                    } label: {
                        Label("Save to Photos", systemImage: "square.and.arrow.down")
                    }
                    .buttonStyle(.borderedProminent)
                    if let img = rendered {
                        let image = Image(uiImage: img)
                        ShareLink(item: image, preview: SharePreview("Jom Snap!", image: image)) {
                            Label("Share", systemImage: "square.and.arrow.up")
                        }
                        .buttonStyle(.bordered)
                    }
                    Button(role: .destructive) {
                        confirmDelete = true
                    } label: {
                        Label("Delete", systemImage: "trash")
                    }
                    .buttonStyle(.bordered)
                }
                if let status { Text(status).font(.footnote).foregroundStyle(.secondary) }
            }
            .padding()
        }
        .navigationTitle(snapshot.title)
        .onAppear { rendered = engine.renderImage(snapshot) }
        .confirmationDialog("Save this snapshot to Photos?", isPresented: $confirmSave, titleVisibility: .visible) {
            Button("Save") {
                engine.save(snapshot) { ok in status = ok ? "Saved to Photos." : "Couldn't save. Check Photos access in Settings." }
            }
            Button("Cancel", role: .cancel) {}
        }
        .confirmationDialog("Delete this snapshot?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                engine.deleteSnapshots([snapshot.id])
                dismiss()
            }
            Button("Cancel", role: .cancel) {}
        }
    }
}
