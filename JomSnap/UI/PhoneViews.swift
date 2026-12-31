import SwiftUI

// Every phone screen uses the game's own look (a pale page, white panels with a soft lip, one red button) instead of
// iOS lists and navigation bars. Kelvin asked for no iOS-style menus.

/// The phone screen. With a TV connected the phone is the remote; without one it shows the game.
struct PhoneRootView: View {
    @ObservedObject var engine: GameEngine
    @State private var panel: PanelPage?
    /// The TV went away in the middle of a round, so the game was paused.
    @State private var lostTV = false

    private var remote: Bool { engine.tvConnected && !engine.settings.tabletop }

    var body: some View {
        ZStack {
            if remote {
                RemoteScreen(engine: engine) { panel = $0 }
            } else {
                GameScreenView(engine: engine, isTV: false, boost: engine.settings.tabletop ? 1.25 : 1,
                               onPlayers: { panel = .players }, onGallery: { panel = .gallery })
                GearButton { panel = engine.phase == .title ? .settings : .home }
                    // The scores are at the top while playing, so the button moves to the bottom corner.
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: engine.phase.inRound && engine.phase != .modeIntro && engine.phase != .scoreboard ? .bottomTrailing : .topTrailing)
                    .padding(.vertical, 14)
                    .padding(.trailing, 20)
                if lostTV && engine.isPaused { lostCard }
            }
            if let page = panel {
                PanelHost(engine: engine, start: page) { panel = nil }
                    .transition(.move(edge: .bottom))
                    .onAppear { ScreenDimmer.restore() }
            }
        }
        .animation(Theme.bounce, value: panel)
        #if DEBUG
        .onAppear { if let p = ScreenshotDemo.panel { panel = p } }
        .modifier(DemoAspect())
        #endif
        .onChange(of: engine.tvConnected) { _, now in
            if now {
                lostTV = false
            } else if engine.phase.inRound {
                if !engine.isPaused { engine.togglePause() }
                lostTV = true
            }
        }
        .persistentSystemOverlays(.hidden)
    }

    private var lostCard: some View {
        VStack(spacing: 14) {
            Text("The TV disconnected").font(Theme.font(26, .black)).foregroundStyle(Theme.ink)
            Text("Your game is paused. Connect the TV again, or carry on here.")
                .font(Theme.font(17)).foregroundStyle(Theme.soft)
                .multilineTextAlignment(.center)
            ThemeButton(title: "Carry on here", symbol: "play.fill", look: .main) {
                lostTV = false
                if engine.isPaused { engine.togglePause() }
            }
        }
        .padding(24)
        .frame(maxWidth: 380)
        .panel(radius: 34, depth: 7)
        .padding(20)
    }
}

/// Round white gear button, the same everywhere.
struct GearButton: View {
    var symbol = "gearshape.fill"
    var label = "Settings"
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 23, weight: .black))
                .foregroundStyle(Theme.ink)
                .frame(width: 54, height: 54)
                .panel(radius: 27, depth: 5)
        }
        .buttonStyle(PressButtonStyle())
        .accessibilityLabel(label)
    }
}

/// Turns the phone's brightness down while the TV is showing the game, and back up afterwards.
enum ScreenDimmer {
    private static var saved: CGFloat?

    /// Dim, never black: whoever holds the phone can still find Pause at a glance.
    static func dim() {
        guard saved == nil, let screen = phoneScreen, screen.brightness > 0.15 else { return }
        saved = screen.brightness
        screen.brightness = 0.15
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

/// The phone while the TV plays: everything needed to run the game, without going back to the TV or restarting
/// AirPlay (Kelvin, 2026-12-30: "a simple control screen on the phone"). It dims a little while after the last touch
/// during a round, to save battery and heat, and lights up again at the next one.
struct RemoteScreen: View {
    @ObservedObject var engine: GameEngine
    let open: (PanelPage) -> Void
    /// Counts touches, so the wait for dimming starts again after each.
    @State private var touches = 0

    private struct Wait: Equatable, Hashable {
        let touches: Int
        let playing: Bool
    }

    var body: some View {
        ThemeScreen(title: nil) {
            RemotePanel(engine: engine, push: { ScreenDimmer.restore(); open($0) }, close: {})
        }
        .simultaneousGesture(TapGesture().onEnded {
            ScreenDimmer.restore()
            touches += 1
        })
        .task(id: Wait(touches: touches, playing: engine.phase.inRound && !engine.isPaused)) {
            ScreenDimmer.restore()
            guard engine.phase.inRound, !engine.isPaused else { return }
            try? await Task.sleep(nanoseconds: 12_000_000_000)
            if !Task.isCancelled { ScreenDimmer.dim() }
        }
        .onDisappear { ScreenDimmer.restore() }
    }
}

// MARK: - Panel pages (our own simple navigation, no iOS navigation bar)

enum PanelPage: Hashable {
    case home, settings, players, newPlayer, editPlayer(UUID), retake(UUID), gallery, snapshot(UUID), fixPlayer(Int)
}

struct PanelHost: View {
    @ObservedObject var engine: GameEngine
    let close: () -> Void
    @State private var stack: [PanelPage]
    @StateObject private var picking = SnapPicking()

    init(engine: GameEngine, start: PanelPage, close: @escaping () -> Void) {
        self.engine = engine
        self.close = close
        _stack = State(initialValue: [start])
    }

    var body: some View {
        ZStack {
            // An open snap lies on top of the gallery, so going back finds the gallery where it was scrolled to.
            screen((openSnap == nil ? stack.last : stack.dropLast().last) ?? .home).accessibilityHidden(openSnap != nil)
            if let openSnap { screen(openSnap) }
        }
        .animation(Theme.bounce, value: stack)
    }

    private func screen(_ page: PanelPage) -> some View {
        ThemeScreen(title: title(page), back: stack.count > 1 ? { stack.removeLast() } : nil, close: close,
                    footer: page == .gallery ? AnyView(GalleryBar(picking: picking)) : nil) {
            content(page)
        }
    }

    private var openSnap: PanelPage? {
        if case .snapshot? = stack.last { return stack.last }
        return nil
    }

    private func push(_ p: PanelPage) { stack.append(p) }
    private func pop() { if stack.count > 1 { stack.removeLast() } else { close() } }

    private func title(_ p: PanelPage) -> String {
        switch p {
        case .home: return "Controls"
        case .settings: return "Settings"
        case .players: return "Players"
        case .newPlayer: return "New player"
        case .editPlayer: return "Edit player"
        case .retake: return "New photo"
        case .gallery: return "Snapshots"
        case .snapshot: return "Snapshot"
        case .fixPlayer: return "Find a player"
        }
    }

    @ViewBuilder private func content(_ p: PanelPage) -> some View {
        switch p {
        case .home: RemotePanel(engine: engine, push: push, close: close)
        case .settings: SettingsPanel(engine: engine, push: push, close: close)
        case .players: PlayersPanel(engine: engine, push: push)
        case .newPlayer: CapturePanel(engine: engine, retakeID: nil, done: pop)
        case let .editPlayer(id): EditPlayerPanel(engine: engine, profileID: id, push: push, done: pop)
        case let .retake(id): CapturePanel(engine: engine, retakeID: id, done: pop)
        case .gallery: GalleryPanel(picking: picking, push: push)
        case let .snapshot(id): SnapshotPanel(snapID: id, done: pop)
        case let .fixPlayer(id): FixPlayerPanel(engine: engine, playerID: id, done: pop)
        }
    }
}

// MARK: - Themed building blocks

/// A full-screen page: a title at the left with a round back button, a close button at the right.
struct ThemeScreen<Content: View>: View {
    /// Nil: no header at all.
    let title: String?
    var back: (() -> Void)?
    var close: (() -> Void)?
    /// Stays at the bottom while the page scrolls.
    var footer: AnyView?
    @ViewBuilder let content: () -> Content

    /// Pages open at the top. The screenshot job's crash log shot opens Settings at the bottom instead.
    private var startAnchor: UnitPoint {
        #if DEBUG
        if ScreenshotDemo.scene == "crashlog" { return .bottom }
        #endif
        return .top
    }

    var body: some View {
        ZStack {
            Theme.page.ignoresSafeArea()
            VStack(spacing: 0) {
                if let title {
                    HStack(spacing: 14) {
                        if let back { GearButton(symbol: "chevron.left", label: "Back", action: back) }
                        Text(title)
                            .font(Theme.font(33, .black)).foregroundStyle(Theme.ink)
                            .lineLimit(1).minimumScaleFactor(0.6)
                        Spacer(minLength: 0)
                        if let close { GearButton(symbol: "xmark", label: "Close", action: close) }
                    }
                    .frame(minHeight: 60)
                    .padding(.horizontal, 20)
                    .padding(.top, 10)
                    .padding(.bottom, 6)
                    .frame(maxWidth: 720)
                }
                ScrollView {
                    VStack(spacing: 22) { content() }
                        .padding(.horizontal, 18)
                        .padding(.top, 14)
                        .padding(.bottom, 40)
                        .frame(maxWidth: 720)
                        .frame(maxWidth: .infinity)
                }
                .defaultScrollAnchor(startAnchor)
                if let footer { footer }
            }
        }
    }
}

/// A heading with a white panel under it.
struct ThemeCard<Content: View>: View {
    let title: String
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            Text(title)
                .font(Theme.font(22, .black)).foregroundStyle(Theme.ink)
                .padding(.leading, 6)
            VStack(alignment: .leading, spacing: 0) { content() }
                .padding(.horizontal, 20).padding(.vertical, 5)
                .frame(maxWidth: .infinity, alignment: .leading)
                .panel(radius: 28, depth: 5)
        }
    }
}

/// One line in a card: a label on the left and a control on the right.
struct ThemeRow<Control: View>: View {
    let label: String
    var detail: String?
    @ViewBuilder let control: () -> Control

    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 1) {
                Text(label).font(Theme.font(18, .black)).foregroundStyle(Theme.ink)
                if let detail {
                    Text(detail).font(Theme.font(14)).foregroundStyle(Theme.soft)
                }
            }
            Spacer(minLength: 8)
            control()
        }
        .padding(.vertical, 10)
        .frame(minHeight: 58)
    }
}

struct ThemeToggle: View {
    @Binding var isOn: Bool

    var body: some View {
        ZStack(alignment: isOn ? .trailing : .leading) {
            Capsule().fill(isOn ? Theme.green : Theme.track)
            Circle().fill(Color.white).padding(4)
        }
        .frame(width: 66, height: 38)
        .contentShape(Rectangle())
        .onTapGesture {
            withAnimation(Theme.bounce) { isOn.toggle() }
            SoundFX.shared.tick()
        }
        .accessibilityLabel(isOn ? "On" : "Off")
    }
}

/// Pill choices in a row (our own segmented control).
struct ThemeChoice<T: Hashable>: View {
    let options: [T]
    @Binding var selection: T
    let label: (T) -> String

    var body: some View {
        HStack(spacing: 2) {
            ForEach(options, id: \.self) { o in
                let on = o == selection
                Text(label(o))
                    .font(Theme.font(14, .black))
                    .foregroundStyle(on ? Color.white : Theme.ink)
                    .padding(.horizontal, 10).padding(.vertical, 8)
                    .background(Capsule().fill(on ? Theme.ink : Color.clear))
                    .contentShape(Rectangle())
                    .onTapGesture {
                        withAnimation(Theme.bounce) { selection = o }
                        SoundFX.shared.tick()
                    }
            }
        }
        .padding(3)
        .background(Capsule().fill(Theme.well))
    }
}

/// A big rounded button: red for the one main thing to do on a page, white for the rest.
struct ThemeButton: View {
    enum Look { case main, plain, danger }

    let title: String
    var symbol: String?
    var look = Look.plain
    let action: () -> Void

    var body: some View {
        Button {
            SoundFX.shared.tick()
            action()
        } label: {
            HStack(spacing: 10) {
                if let symbol { Image(systemName: symbol).font(.system(size: look == .main ? 24 : 20, weight: .black)) }
                Text(title).lineLimit(1).minimumScaleFactor(0.6)
            }
            .font(Theme.font(look == .main ? 26 : 19, .black))
            .foregroundStyle(look == .main ? Color.white : (look == .danger ? ScoreboardOverlay.minus : Theme.ink))
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity, minHeight: look == .main ? 78 : 64)
            .panel(look == .main ? Theme.red : .white, lip: look == .main ? Theme.redLip : Theme.lip,
                   radius: look == .main ? 39 : 28, depth: look == .main ? 7 : 5)
        }
        .buttonStyle(PressButtonStyle())
    }
}

/// A button for something that can't be undone: it asks "Tap again" instead of popping up an iOS alert.
struct ConfirmButton: View {
    let title: String
    var armedTitle = "Tap again"
    var symbol = "trash.fill"
    var look = ThemeButton.Look.danger
    let action: () -> Void
    @State private var armed = false

    var body: some View {
        ThemeButton(title: armed ? armedTitle : title, symbol: symbol, look: armed ? .main : look) {
            if armed {
                armed = false
                action()
            } else {
                armed = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 3) { armed = false }
            }
        }
    }
}

/// Game world or real room, as two pictures of the same moment (Kelvin, 2026-12-30: "make the game world a setting so I
/// can switch between game world and real world").
struct WorldSwitch: View {
    @Binding var gameWorld: Bool
    var tall = false

    var body: some View {
        HStack(spacing: 14) {
            choice("SwitchWorld", "Game world", true)
            choice("SwitchRoom", "Real room", false)
        }
    }

    private func choice(_ art: String, _ title: String, _ value: Bool) -> some View {
        let on = gameWorld == value
        return Button {
            SoundFX.shared.tick()
            withAnimation(Theme.bounce) { gameWorld = value }
        } label: {
            VStack(spacing: 0) {
                Color.clear
                    .frame(height: tall ? 150 : 76)
                    .overlay { Image(art).resizable().interpolation(.high).scaledToFill() }
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                Text(title).font(Theme.font(tall ? 20 : 17, .black)).foregroundStyle(Theme.ink)
                    .frame(height: tall ? 48 : 36)
            }
            .padding(.horizontal, 6).padding(.top, 6)
            .panel(radius: 26, depth: 5)
            .overlay {
                if on {
                    RoundedRectangle(cornerRadius: 28, style: .continuous).stroke(Theme.blue, lineWidth: 5).padding(-2)
                }
            }
            .overlay(alignment: .topTrailing) {
                if on {
                    Image(systemName: "checkmark")
                        .font(.system(size: 16, weight: .black)).foregroundStyle(.white)
                        .frame(width: 34, height: 34)
                        .background(Circle().fill(Theme.blue))
                        .overlay(Circle().stroke(Color.white, lineWidth: 3))
                        .offset(x: 6, y: -8)
                }
            }
        }
        .buttonStyle(PressButtonStyle())
        .accessibilityLabel(on ? "\(title), on" : title)
    }
}

/// Small +/- stepper with the value in the middle.
struct ThemeStepper: View {
    let text: String
    let minus: () -> Void
    let plus: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            round("minus", minus)
            Text(text).font(Theme.font(18, .black)).foregroundStyle(Theme.ink).frame(minWidth: 44)
            round("plus", plus)
        }
    }

    private func round(_ s: String, _ a: @escaping () -> Void) -> some View {
        Image(systemName: s)
            .font(.system(size: 16, weight: .black)).foregroundStyle(Theme.ink)
            .frame(width: 44, height: 44)
            .background(Circle().fill(Theme.well))
            .onTapGesture {
                SoundFX.shared.tick()
                a()
            }
    }
}

/// Text field in a rounded white well.
struct ThemeField: View {
    let placeholder: String
    @Binding var text: String

    var body: some View {
        TextField(placeholder, text: $text)
            .font(Theme.font(22, .heavy))
            .foregroundStyle(Theme.ink)
            .textInputAutocapitalization(.words)
            .padding(.horizontal, 18).padding(.vertical, 12)
            .panel(radius: 28, depth: 5)
    }
}

/// A number of seconds typed in (Kelvin, 2026-12-11: "1.5 1.8 2.5 seconds"), in a small white well with an "s".
/// Anything outside `range`, or not a number, goes back to the last good value when typing ends. A comma works
/// as the decimal point too. The number pad has no return key, so a tick button ends typing.
struct SecondsField: View {
    @Binding var value: Double
    let range: ClosedRange<Double>
    @State private var text = ""
    @FocusState private var typing: Bool

    var body: some View {
        HStack(spacing: 8) {
            HStack(spacing: 2) {
                TextField("3", text: $text)
                    .keyboardType(.decimalPad)
                    .focused($typing)
                    .multilineTextAlignment(.trailing)
                    .frame(width: 52)
                Text("s")
            }
            .font(Theme.font(20, .black))
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 14).padding(.vertical, 8)
            .background(Capsule().fill(Theme.well))
            .overlay(Capsule().stroke(typing ? Theme.blue : Color.clear, lineWidth: 3))
            .onTapGesture { typing = true }
            if typing {
                Image(systemName: "checkmark")
                    .font(.system(size: 15, weight: .black)).foregroundStyle(.white)
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(Theme.green))
                    .onTapGesture { typing = false }
            }
        }
        .onAppear { text = GameSettings.secondsText(value) }
        .onChange(of: text) { _, t in
            // Saved as soon as it reads as a good number, so leaving the page mid-edit keeps it.
            if let v = Self.parse(t), range.contains(v) { value = v }
        }
        .onChange(of: typing) { _, now in
            if !now { text = GameSettings.secondsText(value) }
        }
    }

    /// A typed number, to a tenth of a second.
    static func parse(_ t: String) -> Double? {
        let clean = t.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        guard let v = Double(clean), v.isFinite else { return nil }
        return (v * 10).rounded() / 10
    }
}

struct ThemeNote: View {
    let text: String
    var body: some View {
        Text(text)
            .font(Theme.font(15))
            .foregroundStyle(Theme.soft)
            .padding(.vertical, 10)
            .fixedSize(horizontal: false, vertical: true)
    }
}

// MARK: - The remote

/// Everything that runs the game from the phone: what is on, the one main button for this moment, who the camera sees,
/// the world switch, and the rest. The same page opens from the gear button when the game is on the phone itself.
struct RemotePanel: View {
    @ObservedObject var engine: GameEngine
    @ObservedObject private var store = ProfileStore.shared
    @ObservedObject private var music = Music.shared
    let push: (PanelPage) -> Void
    let close: () -> Void

    init(engine: GameEngine, push: @escaping (PanelPage) -> Void, close: @escaping () -> Void) {
        self.engine = engine
        self.push = push
        self.close = close
    }

    var body: some View {
        VStack(spacing: 16) {
            nowPlaying
            mainButton
            if engine.phase == .setup { GamePickerGrid(engine: engine, picked: close) }
            if !people.isEmpty { peopleCard }
            WorldSwitch(gameWorld: $engine.settings.gameWorld)
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)], spacing: 16) { more }
            HStack(spacing: 12) {
                Image(systemName: "music.note").font(.system(size: 20, weight: .black))
                Text("Music").font(Theme.font(19, .black))
                Spacer()
                ThemeToggle(isOn: $music.enabled)
            }
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 20)
            .frame(height: 64)
            .panel(radius: 28, depth: 5)
        }
        if engine.phase == .identify && !engine.players.isEmpty && !store.profiles.isEmpty {
            WhosWhoCard(engine: engine)
        }
    }

    // MARK: What is on

    private var nowPlaying: some View {
        HStack(spacing: 14) {
            Image(engine.phase.inRound || engine.phase == .results ? engine.mode.kind.art : "TileParty")
                .resizable().interpolation(.high).scaledToFill()
                .frame(width: 104, height: 78)
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            VStack(alignment: .leading, spacing: 1) {
                Text(headline).font(Theme.font(25, .black)).foregroundStyle(Theme.ink)
                    .lineLimit(1).minimumScaleFactor(0.6)
                Text(status).font(Theme.font(16)).foregroundStyle(Theme.soft)
                    .lineLimit(2).minimumScaleFactor(0.8)
            }
            Spacer(minLength: 0)
        }
        .padding(8)
        .panel(radius: 32, depth: 5)
    }

    private var headline: String {
        switch engine.phase {
        case .needsCamera: return "Camera is off"
        case .title: return "Jom Snap!"
        case .identify: return "Who’s playing?"
        case .setup: return engine.showingStages ? engine.stagesFor.title : "Pick a game"
        default: return engine.mode.kind.title
        }
    }

    private var status: String {
        let place = engine.tvConnected ? ", on the TV" : ""
        switch engine.phase {
        case .needsCamera: return "The game needs the camera to see players."
        case .title: return "Ready to play" + place
        case .identify:
            let team = engine.identifyTeam
            return team.isEmpty ? "Stand in view and look at the camera" : "Found \(GameEngine.joined(team.map(\.name)))"
        case .setup: return engine.showingStages ? "Tap a stage to start" : "Tap one, or P1 picks by hand"
        case .results: return "Match over"
        default: return (engine.isPaused ? "Paused, round" : "Round") + " \(engine.round + 1) of \(engine.totalRounds)" + place
        }
    }

    @ViewBuilder private var mainButton: some View {
        switch engine.phase {
        case .title:
            ThemeButton(title: "Play", symbol: "play.fill", look: .main) {
                engine.startFromTitle()
                close()
            }
        case .identify:
            ThemeButton(title: "Let’s play!", look: .main) {
                engine.lockPlayers()
                close()
            }
            .disabled(engine.identifyTeam.isEmpty)
            .opacity(engine.identifyTeam.isEmpty ? 0.45 : 1)
        case .setup:
            EmptyView()
        case .results:
            if let next = engine.nextStage {
                ThemeButton(title: "Next stage", symbol: "play.fill", look: .main) {
                    engine.pick(stage: next)
                    close()
                }
            } else {
                ThemeButton(title: "Play again", symbol: "arrow.clockwise", look: .main) { engine.startMatch(); close() }
            }
        case .needsCamera:
            ThemeButton(title: "Open iPhone Settings", symbol: "camera.fill", look: .main) {
                if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
            }
        default:
            ThemeButton(title: engine.isPaused ? "Carry on" : "Pause", symbol: engine.isPaused ? "play.fill" : "pause.fill", look: .main) {
                engine.togglePause()
            }
        }
    }

    // MARK: Who the camera sees

    private var people: [Player] { [Phase.title, .needsCamera, .identify].contains(engine.phase) ? [] : engine.players }

    /// Tapping a player opens a still picture where the host taps the right person: for a player the game lost, or one
    /// it follows on the wrong body.
    private var peopleCard: some View {
        VStack(spacing: 10) {
            HStack(alignment: .top, spacing: 4) {
                ForEach(people) { p in person(p) }
            }
            Text("Wrong or missing? Tap a player to fix it.")
                .font(Theme.font(15)).foregroundStyle(Theme.soft)
        }
        .padding(.horizontal, 12).padding(.vertical, 13)
        .panel(radius: 32, depth: 5)
    }

    private func person(_ p: Player) -> some View {
        let seen = engine.clock - p.lastSeen < 2
        return Button {
            SoundFX.shared.tick()
            push(.fixPlayer(p.id))
        } label: {
            VStack(spacing: 5) {
                BuddyView(slot: p.slot, size: 58, border: false).opacity(seen ? 1 : 0.4)
                Text(p.name).font(Theme.font(17, .black)).foregroundStyle(Theme.ink)
                    .lineLimit(1).minimumScaleFactor(0.6)
                Text(seen ? "Seen" : "Find")
                    .font(Theme.font(14, .black))
                    .foregroundStyle(seen ? ScoreboardOverlay.plus : Color.white)
                    .padding(.horizontal, 13)
                    .frame(height: 26)
                    .background(Capsule().fill(seen ? Theme.green.opacity(0.16) : Theme.red))
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressButtonStyle())
        .accessibilityLabel(seen ? "\(p.name), seen. Fix" : "\(p.name), missing. Find")
    }

    // MARK: The rest

    /// Ending a match or leaving it for another game throws the round away, so both ask for a second tap.
    @ViewBuilder private var more: some View {
        switch engine.phase {
        case .title, .needsCamera:
            ThemeButton(title: "Players", symbol: "person.2.fill") { push(.players) }
        case .identify:
            ThemeButton(title: "New player", symbol: "plus") { push(.newPlayer) }
            ThemeButton(title: "Players", symbol: "person.2.fill") { push(.players) }
            ThemeButton(title: "Title screen", symbol: "house.fill") { engine.goToTitle() }
        case .setup:
            ThemeButton(title: "Players", symbol: "person.2.fill") { engine.changePlayers() }
            ThemeButton(title: "Title screen", symbol: "house.fill") { engine.goToTitle() }
        case .results:
            if engine.nextStage != nil {
                ThemeButton(title: "Play again", symbol: "arrow.clockwise") { engine.startMatch(); close() }
            }
            ThemeButton(title: "Pick a game", symbol: "square.grid.2x2.fill") { engine.openMenu() }
            ThemeButton(title: "Players", symbol: "person.2.fill") { engine.changePlayers() }
            ThemeButton(title: "Title screen", symbol: "house.fill") { engine.goToTitle() }
        default:
            ThemeButton(title: "Skip ahead", symbol: "forward.fill") { engine.skip() }
            ConfirmButton(title: "Pick a game", symbol: "square.grid.2x2.fill", look: .plain) { engine.openMenu() }
            ConfirmButton(title: "End match", symbol: "flag.checkered", look: .plain) { engine.endMatch() }
        }
        ThemeButton(title: "Snaps", symbol: "photo.on.rectangle.angled") { push(.gallery) }
        ThemeButton(title: "Settings", symbol: "gearshape.fill") { push(.settings) }
    }
}

/// Every game as a tappable tile, for picking from the phone. A game opens its stages (on the phone and on the
/// big screen); a stage starts the match.
struct GamePickerGrid: View {
    @ObservedObject var engine: GameEngine
    let picked: () -> Void

    private let columns = [GridItem(.adaptive(minimum: 104), spacing: 12)]

    var body: some View {
        VStack(spacing: 14) {
            LazyVGrid(columns: columns, spacing: 14) {
                if engine.showingStages {
                    ForEach(GameStage.all(engine.stagesFor)) { stageTile($0) }
                } else {
                    ForEach(MenuPages.all, id: \.self) { gameTile($0) }
                }
            }
            if engine.showingStages {
                ThemeButton(title: "All games", symbol: "chevron.left") { engine.closeStages() }
            }
        }
    }

    private func gameTile(_ t: MenuTile) -> some View {
        var title = "Party Mix", art = "TileParty"
        if case let .mode(k) = t {
            title = k.title
            art = k.art
        }
        return tile(title, art) {
            engine.choose(t)
            // A game shows its stages first; Party mode starts straight away.
            if case .party = t { picked() }
        }
    }

    private func stageTile(_ st: GameStage) -> some View {
        tile("\(st.number). \(st.title)", st.art == st.kind.art ? st.kind.art : st.art, stars: engine.stars(st), whole: st.art != st.kind.art) {
            engine.pick(stage: st)
            picked()
        }
    }

    private func tile(_ title: String, _ art: String, stars: Int? = nil, whole: Bool = false, action: @escaping () -> Void) -> some View {
        Button {
            SoundFX.shared.good()
            action()
        } label: {
            VStack(spacing: 4) {
                Theme.well
                    .frame(height: 76)
                    .overlay {
                        // A prop is shown whole; a game's scene fills the frame.
                        if whole {
                            Image(art).resizable().interpolation(.high).scaledToFit().padding(5)
                        } else {
                            Image(art).resizable().interpolation(.high).scaledToFill()
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 19, style: .continuous))
                Text(title)
                    .font(Theme.font(14, .black)).foregroundStyle(Theme.ink)
                    .multilineTextAlignment(.center)
                    .lineLimit(2).minimumScaleFactor(0.8)
                    .frame(maxWidth: .infinity, minHeight: 34)
                if let stars {
                    HStack(spacing: 2) {
                        ForEach(0..<3, id: \.self) { k in
                            Image(systemName: "star.fill").foregroundStyle(k < stars ? Theme.sun : Theme.track)
                        }
                    }
                    .font(.system(size: 13, weight: .black))
                    .padding(.bottom, 5)
                }
            }
            .padding(.horizontal, 6).padding(.top, 6).padding(.bottom, 3)
            .panel(radius: 24, depth: 5)
        }
        .buttonStyle(PressButtonStyle())
    }
}

/// Fix who's who by hand on "Who's playing?": tap a person to cycle through the saved players (and "Not playing").
struct WhosWhoCard: View {
    @ObservedObject var engine: GameEngine
    @ObservedObject private var store = ProfileStore.shared

    var body: some View {
        ThemeCard(title: "Who's who") {
            ThemeNote(text: "Faces are matched to saved players here. If one is wrong, tap it to pick the right player. Anyone left as Not playing stays out.")
            ForEach(engine.players) { p in
                ThemeRow(label: p.profileName ?? "Not playing", detail: engine.manualProfiles.contains(p.id) ? "Set by hand" : nil) {
                    HStack(spacing: 6) {
                        if p.profileID != nil {
                            AvatarView(player: p, size: 44)
                        } else {
                            // Grey "?", like the tag over their head: not a player.
                            UnknownBubble(size: 44)
                        }
                    }
                }
                .contentShape(Rectangle())
                .onTapGesture { cycle(p) }
            }
        }
    }

    private func cycle(_ p: Player) {
        let ids: [UUID?] = [nil] + store.profiles.map { Optional($0.id) }
        let i = ids.firstIndex(of: p.profileID) ?? 0
        engine.setProfile(ids[(i + 1) % ids.count], for: p.id)
        SoundFX.shared.tick()
    }
}

// MARK: - Settings

struct SettingsPanel: View {
    @ObservedObject var engine: GameEngine
    @ObservedObject private var music = Music.shared
    let push: (PanelPage) -> Void
    let close: () -> Void

    var body: some View {
        ThemeCard(title: "Where you play") {
            WorldSwitch(gameWorld: $engine.settings.gameWorld, tall: true).padding(.top, 14)
            ThemeNote(text: "Game world puts you inside the night market. Real room keeps your room behind you. If the phone gets hot, the game shows the real room until it cools down.")
        }
        ThemeCard(title: "Game") {
            ThemeRow(label: "Rounds per game") {
                ThemeStepper(text: "\(engine.settings.roundsPerMatch)",
                             minus: { engine.settings.roundsPerMatch = max(3, engine.settings.roundsPerMatch - 1) },
                             plus: { engine.settings.roundsPerMatch = min(10, engine.settings.roundsPerMatch + 1) })
            }
            ThemeRow(label: "Hold to pick", detail: "Seconds a hand stays on a tile, 1 to 10") {
                SecondsField(value: $engine.settings.pointerHold, range: GameSettings.holdRange)
            }
            ThemeRow(label: "Music") { ThemeToggle(isOn: $music.enabled) }
            ThemeRow(label: "Announcer voice") { ThemeToggle(isOn: $engine.settings.announcer) }
            ThemeRow(label: "Upper body only", detail: "For small rooms") { ThemeToggle(isOn: $engine.settings.upperBodyOnly) }
        }
        ThemeCard(title: "Camera") {
            ThemeRow(label: "Camera") {
                ThemeChoice(options: CameraChoice.allCases, selection: $engine.settings.camera) { c in
                    switch c {
                    case .back: return "Wide"
                    case .ultraWide: return "Ultra wide"
                    case .front: return "Front"
                    }
                }
            }
            ThemeRow(label: "Mirror view") { ThemeToggle(isOn: $engine.settings.mirrorView) }
            ThemeRow(label: "Rotation") {
                ThemeChoice(options: [-1, 0, 90, 180, 270], selection: $engine.settings.cameraRotation) { $0 < 0 ? "Auto" : "\($0)°" }
            }
        }
        if engine.settings.tabletop {
            ThemeCard(title: "Tabletop") {
                ThemeRow(label: "Screen") {
                    ThemeChoice(options: TabletopOrientation.allCases, selection: $engine.settings.tabletopOrientation) { o in
                        switch o {
                        case .auto: return "Auto"
                        case .portrait: return "Portrait"
                        case .landscape: return "Landscape"
                        }
                    }
                }
                ThemeNote(text: "No TV connected: the game plays on this screen. Turn on AirPlay Screen Mirroring to switch to TV mode.")
            }
        } else {
            ThemeCard(title: "TV") {
                ThemeRow(label: "TV delay", detail: "Shifts warnings to match the TV") {
                    ThemeStepper(text: String(format: "%.1f s", engine.settings.tvDelay),
                                 minus: { engine.settings.tvDelay = max(0, (engine.settings.tvDelay - 0.1) * 10).rounded() / 10 },
                                 plus: { engine.settings.tvDelay = min(1.5, (engine.settings.tvDelay + 0.1) * 10).rounded() / 10 })
                }
            }
        }
        ThemeCard(title: "Players") {
            ThemeRow(label: "Players & priority", detail: "\(ProfileStore.shared.profiles.count) saved") {
                Image(systemName: "chevron.right").font(.system(size: 18, weight: .black)).foregroundStyle(Theme.ink)
            }
            .contentShape(Rectangle()).onTapGesture { push(.players) }
            if engine.phase != .title {
                ThemeRow(label: "Back to title screen") {
                    Image(systemName: "house.fill").font(.system(size: 18, weight: .black)).foregroundStyle(Theme.ink)
                }
                .contentShape(Rectangle()).onTapGesture { engine.goToTitle(); close() }
            }
        }
        ThemeCard(title: "How to play") {
            ThemeNote(text: "P1 (the highest on the players list who is in frame) runs the game. To pick something, raise your right hand and move your animal onto it, then hold still (3 seconds to start with; type another time under Hold to pick, like 1.5). Between rounds, P1 crosses their forearms in an X for 2 seconds to pause, or holds a T-pose to skip. After a pause, anyone raises both hands to carry on.")
            ThemeNote(text: "Music: CC0 tracks from OpenGameArt.org by cynicmusic, CleytonKauffman, Zane Little Music, Of Far Different Nature, Juhani Junkala and celestialghost8. Art: our own 3D night market. Typeface: M PLUS Rounded 1c by the M+ FONTS Project (SIL Open Font License).")
            ThemeNote(text: "Privacy: all camera processing stays on this iPhone. Saved players (name, picture and face signatures) stay on this iPhone and can be deleted any time. Snapshots are saved only when you tap Save.")
        }
        CrashLogCard()
    }
}

/// The game's own log (`Diagnostics`): when it last crashed, where the log is, and a button to send it.
struct CrashLogCard: View {
    var body: some View {
        ThemeCard(title: "Crash log") {
            ThemeRow(label: "Last crash", detail: "The log is also in the Files app, in a Logs folder") {
                Text(Diagnostics.lastCrashText)
                    .font(Theme.font(16, .heavy)).foregroundStyle(Theme.ink)
            }
            ThemeNote(text: "If the game ever closes by itself, open it again and share the log here. It lists what the game was doing (screens, turning and folding the phone, camera, sound), never names or pictures.")
            ShareLink(items: Diagnostics.files) {
                Label("Share log", systemImage: "square.and.arrow.up.fill")
                    .font(Theme.font(19, .black)).foregroundStyle(Theme.ink)
                    .frame(maxWidth: .infinity, minHeight: 64)
                    .panel(radius: 28, depth: 5)
            }
            .buttonStyle(.plain)
            .padding(.top, 4).padding(.bottom, 12)
        }
    }
}

// MARK: - Players (priority order, drag to reorder)

struct PlayersPanel: View {
    @ObservedObject var engine: GameEngine
    @ObservedObject private var store = ProfileStore.shared
    let push: (PanelPage) -> Void

    var body: some View {
        ThemeNote(text: "Only saved players can play: add everyone here first. Order = priority. The highest player in frame is P1 and runs the game. Anyone lower, kids included, takes over when nobody higher is playing. Press and drag a card to move it. Tap a card to edit it.")
            .padding(.horizontal, 14)
            .panel(radius: 24, depth: 5)
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 16)], spacing: 22) {
            ForEach(Array(store.profiles.enumerated()), id: \.element.id) { i, p in
                PlayerCard(profile: p, rank: i + 1, playing: engine.players.contains { $0.profileID == p.id })
                    .onTapGesture { push(.editPlayer(p.id)) }
                    .draggable(p.id.uuidString) {
                        PlayerCard(profile: p, rank: i + 1, playing: false).frame(width: 150)
                    }
                    .dropDestination(for: String.self) { items, _ in
                        guard let s = items.first, let id = UUID(uuidString: s) else { return false }
                        withAnimation(Theme.bounce) { store.move(id, to: i) }
                        SoundFX.shared.good()
                        return true
                    }
            }
            Button { push(.newPlayer) } label: {
                VStack(spacing: 6) {
                    Image(systemName: "plus").font(.system(size: 44, weight: .black))
                    Text("New player").font(Theme.font(20, .black))
                }
                .foregroundStyle(Theme.ink)
                .frame(maxWidth: .infinity, minHeight: 190)
                .background(RoundedRectangle(cornerRadius: 26).stroke(Theme.ink.opacity(0.35), style: StrokeStyle(lineWidth: 4, dash: [12, 8])))
            }
            .buttonStyle(.plain)
        }
        if !store.profiles.isEmpty {
            ConfirmButton(title: "Delete all players and face data") {
                store.deleteAll()
                engine.refreshProfileNames()
            }
        }
    }
}

struct PlayerCard: View {
    let profile: Profile
    let rank: Int
    let playing: Bool

    var body: some View {
        VStack(spacing: 6) {
            ProfileBubble(profile: profile, size: 92)
                .padding(.top, 14)
            Text(profile.name).font(Theme.font(20, .black)).foregroundStyle(Theme.ink).lineLimit(1)
            // Players saved from a game by older versions kept their small in-game face; ask for a proper photo.
            if (ProfileStore.shared.image(for: profile)?.width ?? 0) < 512 {
                Text("Tap to retake photo")
                    .font(Theme.font(12, .black)).foregroundStyle(Theme.red)
                    .padding(.bottom, 12)
            } else {
                Text(playing ? "Playing now" : "Drag to reorder")
                    .font(Theme.font(12, .bold)).foregroundStyle(Theme.soft)
                    .padding(.bottom, 12)
            }
        }
        .frame(maxWidth: .infinity)
        .panel(lip: profile.color, radius: 28, depth: 6)
        .overlay(alignment: .topLeading) {
            ZStack {
                // A plain number for everyone: a crown on #1 read as "the winner" (Kelvin, 2026-12-11).
                Circle().fill(Theme.well)
                Text("\(rank)").font(Theme.font(16, .black)).foregroundStyle(Theme.ink)
            }
            .frame(width: 34, height: 34)
            .padding(8)
        }
    }
}

struct EditPlayerPanel: View {
    @ObservedObject var engine: GameEngine
    let profileID: UUID
    let push: (PanelPage) -> Void
    let done: () -> Void
    @ObservedObject private var store = ProfileStore.shared
    @State private var name = ""

    var body: some View {
        if let p = store.profile(profileID) {
            ProfileBubble(profile: p, size: 150)
                .padding(.top, 10)
            ThemeField(placeholder: "Name", text: $name)
                .onSubmit { save() }
            ThemeButton(title: "Take a new photo", symbol: "camera.fill") { push(.retake(p.id)) }
            ThemeButton(title: "Save", symbol: "checkmark", look: .main) { save(); done() }
            ConfirmButton(title: "Delete \(p.name)") {
                store.delete([p.id])
                engine.refreshProfileNames()
                done()
            }
            .onAppear { name = p.name }
        }
    }

    private func save() {
        store.rename(profileID, to: name)
        engine.refreshProfileNames()
    }
}

/// Takes a profile picture with the game camera: live preview with a face guide, a 3-2-1 countdown,
/// then a check that a clear face was found. Also used to retake an existing player's photo.
struct CapturePanel: View {
    @ObservedObject var engine: GameEngine
    let retakeID: UUID?
    let done: () -> Void
    @State private var name = ""
    @State private var countdown: Int?
    @State private var shot: VisionJobs.ProfileShot?
    @State private var extraSignature: [Float]?
    @State private var message: String?
    @State private var busy = false

    var body: some View {
        ZStack {
            preview
            if shot == nil {
                Circle().stroke(Color.white, style: StrokeStyle(lineWidth: 4, dash: [12, 8])).padding(40)
                if let c = countdown {
                    Text("\(c)").font(Theme.font(120, .black)).foregroundStyle(.white).outlined(Theme.ink, width: 4)
                }
            }
        }
        .frame(width: 280, height: 280)
        .clipShape(Circle())
        .overlay(Circle().stroke(Color.white, lineWidth: 8))
        .background(Circle().fill(Theme.lip).offset(y: 7))

        Text(guide)
            .font(Theme.font(17, .heavy)).foregroundStyle(Theme.ink)
            .multilineTextAlignment(.center)
        if let message {
            Text(message).font(Theme.font(16, .heavy)).foregroundStyle(Theme.ink)
                .padding(12).background(Capsule().fill(Theme.sun))
        }
        if engine.liveFrame == nil {
            Text("The camera is off. Tap Start on the title screen first, then come back here.")
                .font(Theme.font(15, .heavy)).foregroundStyle(Theme.ink)
                .padding(12).background(RoundedRectangle(cornerRadius: 16).fill(Color.white))
        }
        if retakeID == nil {
            ThemeField(placeholder: "Name", text: $name)
        }
        if shot == nil {
            ThemeButton(title: "Take picture", symbol: "camera.fill", look: .main) { startCountdown() }
                .disabled(busy || countdown != nil || engine.liveFrame == nil)
        } else {
            HStack(spacing: 12) {
                ThemeButton(title: "Retake", symbol: "arrow.clockwise") {
                    shot = nil
                    message = nil
                }
                ThemeButton(title: "Save", symbol: "checkmark", look: .main) { save() }
                    .disabled(retakeID == nil && name.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
    }

    @ViewBuilder private var preview: some View {
        if let shot {
            Image(decorative: shot.photo, scale: 1).resizable().scaledToFill()
        } else if let frame = engine.liveFrame {
            Image(decorative: frame, scale: 1).resizable().scaledToFill()
        } else {
            Theme.ink
        }
    }

    private var guide: String {
        shot == nil
            ? "Stand in front of the game camera, about 1 m away, facing it. Look at the camera and smile!"
            : "Looking good! Save it, or take another."
    }

    private func save() {
        guard let shot else { return }
        if let id = retakeID {
            ProfileStore.shared.updatePhoto(id, photo: shot.photo, signature: shot.signature)
        } else {
            ProfileStore.shared.add(name: name, photo: shot.photo,
                                    signatures: [shot.signature] + (extraSignature.map { [$0] } ?? []))
        }
        engine.refreshProfileNames()
        done()
    }

    private func startCountdown() {
        message = nil
        countdown = 3
        SoundFX.shared.tick()
        step(3)
    }

    private func step(_ n: Int) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
            if n > 1 {
                countdown = n - 1
                SoundFX.shared.tick()
                step(n - 1)
                return
            }
            countdown = nil
            busy = true
            SoundFX.shared.shutter()
            engine.captureProfileShot { result, extra in
                busy = false
                if let result, result.quality >= 0.2 {
                    shot = result
                    extraSignature = extra
                } else {
                    message = result == nil ? "No face found. Move a little closer and face the camera." : "That one was blurry. Hold still and try again."
                }
            }
        }
    }
}

// MARK: - Snapshots

/// Which snaps are ticked in the gallery. Shared by the grid and the bar under it.
final class SnapPicking: ObservableObject {
    @Published var on = false {
        didSet { if !on { ids = [] } }
    }
    @Published var ids: Set<UUID> = []

    func toggle(_ id: UUID) {
        if ids.contains(id) { ids.remove(id) } else { ids.insert(id) }
    }

    /// Ticks them all, or unticks them if they all were.
    func toggleAll(_ all: [UUID]) {
        if ids.isSuperset(of: all) { ids.subtract(all) } else { ids.formUnion(all) }
    }
}

/// Every snap kept on the phone, newest first, by day.
struct GalleryPanel: View {
    @ObservedObject var picking: SnapPicking
    @ObservedObject private var store = SnapStore.shared
    let push: (PanelPage) -> Void

    init(picking: SnapPicking, push: @escaping (PanelPage) -> Void) {
        self.picking = picking
        self.push = push
    }

    private struct Day: Identifiable {
        let id: Date
        var snaps: [SavedSnap]
        var title: String {
            if Calendar.current.isDateInToday(id) { return "Today" }
            if Calendar.current.isDateInYesterday(id) { return "Yesterday" }
            return id.formatted(date: .abbreviated, time: .omitted)
        }
    }

    private var days: [Day] {
        var out: [Day] = []
        for snap in store.snaps {
            let day = Calendar.current.startOfDay(for: snap.date)
            if out.last?.id == day { out[out.count - 1].snaps.append(snap) } else { out.append(Day(id: day, snaps: [snap])) }
        }
        return out
    }

    var body: some View {
        Group {
            if store.snaps.isEmpty {
                ThemeNote(text: store.loaded ? "No snapshots yet. Play a game and they show up here." : "Opening your snapshots...")
                    .padding(.horizontal, 14)
                    .panel(radius: 24, depth: 5)
            }
            // One lazy grid, so only the pictures on the screen are read.
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 104), spacing: 10)], spacing: 10) {
                ForEach(days) { day in
                    Section {
                        ForEach(day.snaps) { snap in tile(snap) }
                    } header: {
                        header(day)
                    }
                }
            }
        }
        .onDisappear { picking.on = false }
        #if DEBUG
        .task {
            guard ScreenshotDemo.scene == "galleryselect" else { return }
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            picking.on = true
            picking.ids = Set(store.snaps.prefix(5).map(\.id))
        }
        #endif
    }

    private func header(_ day: Day) -> some View {
        let ids = day.snaps.map(\.id)
        return HStack {
            Text(day.title).font(Theme.font(20, .black)).foregroundStyle(Theme.ink)
            Spacer()
            if picking.on {
                SmallPill(title: picking.ids.isSuperset(of: ids) ? "None" : "All \(ids.count)") { picking.toggleAll(ids) }
            }
        }
        .padding(.top, 8)
    }

    private func tile(_ snap: SavedSnap) -> some View {
        let ticked = picking.ids.contains(snap.id)
        return SnapThumb(snap: snap)
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(ticked ? Theme.red : Color.white, lineWidth: ticked ? 6 : 3))
            .overlay(alignment: .topTrailing) {
                if picking.on {
                    Image(systemName: ticked ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 26, weight: .black))
                        .foregroundStyle(ticked ? Theme.red : Color.white)
                        .background(Circle().fill(ticked ? Color.white : Theme.ink.opacity(0.35)))
                        .padding(6)
                }
            }
            .contentShape(Rectangle())
            .onTapGesture {
                if picking.on {
                    picking.toggle(snap.id)
                    SoundFX.shared.tick()
                } else {
                    push(.snapshot(snap.id))
                }
            }
            .accessibilityLabel(snap.title)
            .accessibilityAddTraits(ticked ? [.isButton, .isSelected] : .isButton)
    }
}

/// A small gallery picture, read when it scrolls into view.
struct SnapThumb: View {
    let snap: SavedSnap
    @State private var image: UIImage?

    var body: some View {
        Theme.track
            .aspectRatio(4 / 3, contentMode: .fit)
            .overlay {
                if let image { Image(uiImage: image).resizable().scaledToFill() }
            }
            .clipped()
            .task(id: snap.id) { image = await SnapStore.shared.small(snap) }
    }
}

/// A small tappable pill for the gallery's select controls.
struct SmallPill: View {
    let title: String
    var color: Color = Theme.well
    var textColor: Color = Theme.ink
    let action: () -> Void

    var body: some View {
        Button {
            SoundFX.shared.tick()
            action()
        } label: {
            Text(title)
                .font(Theme.font(16, .black)).foregroundStyle(textColor)
                .lineLimit(1)
                .padding(.horizontal, 16).padding(.vertical, 9)
                .background(Capsule().fill(color))
        }
        .buttonStyle(.plain)
    }
}

/// The bar under the gallery: how many snaps there are and Select; while selecting, what to do with them.
struct GalleryBar: View {
    @ObservedObject var picking: SnapPicking
    @ObservedObject private var store = SnapStore.shared
    @State private var busy = false
    @State private var status: String?

    init(picking: SnapPicking) { self.picking = picking }

    var body: some View {
        if !store.snaps.isEmpty {
            VStack(spacing: 10) {
                if let status {
                    Text(status).font(Theme.font(15, .heavy)).foregroundStyle(Theme.ink)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 14).padding(.vertical, 8)
                        .background(Capsule().fill(Theme.sun))
                }
                HStack(spacing: 10) {
                    Text(summary).font(Theme.font(16, .heavy)).foregroundStyle(Theme.ink)
                        .lineLimit(1).minimumScaleFactor(0.7)
                    Spacer(minLength: 4)
                    if picking.on {
                        SmallPill(title: picking.ids.count == store.snaps.count ? "Select none" : "Select all") {
                            picking.toggleAll(store.snaps.map(\.id))
                        }
                        .disabled(busy)
                        SmallPill(title: "Done", color: Theme.ink, textColor: .white) { picking.on = false }
                            .disabled(busy)
                    } else {
                        SmallPill(title: "Select", color: Theme.ink, textColor: .white) {
                            status = nil
                            picking.on = true
                        }
                    }
                }
                if picking.on {
                    let n = picking.ids.count
                    HStack(spacing: 12) {
                        ThemeButton(title: "Save \(n)", symbol: "square.and.arrow.down.fill", look: .main) { save() }
                        // A new selection has to be confirmed afresh.
                        ConfirmButton(title: "Delete \(n)", armedTitle: "Tap to delete \(n)") { delete() }.id(picking.ids)
                    }
                    .disabled(n == 0 || busy)
                    .opacity(n == 0 || busy ? 0.5 : 1)
                }
            }
            .padding(.horizontal, 18).padding(.vertical, 12)
            .frame(maxWidth: 720)
            .frame(maxWidth: .infinity)
            .background(Color.white.ignoresSafeArea(edges: .bottom))
        }
    }

    private var summary: String {
        if picking.on { return "\(picking.ids.count) selected" }
        let size = ByteCountFormatter.string(fromByteCount: Int64(store.totalBytes), countStyle: .file)
        return "\(Self.snaps(store.snaps.count)) · \(size)"
    }

    private static func snaps(_ n: Int) -> String { n == 1 ? "1 snap" : "\(n) snaps" }

    private func save() {
        let ids = picking.ids
        busy = true
        status = "Saving \(Self.snaps(ids.count)) to Photos..."
        store.saveToPhotos(ids, progress: { status = "Saved \($0) of \(ids.count)..." }) { result in
            busy = false
            switch result {
            case .noAccess:
                status = "Allow Photos for Jom Snap! in iPhone Settings, then try again."
            case let .finished(saved, failed):
                // The saved ones stay ticked, ready to delete from the game; failed ones only, to try again.
                if failed.isEmpty {
                    status = "Saved \(Self.snaps(saved.count)) to Photos."
                } else {
                    picking.ids = failed
                    status = "Saved \(saved.count). \(Self.snaps(failed.count)) didn't save and stay selected."
                }
            }
        }
    }

    private func delete() {
        let n = picking.ids.count
        busy = true
        store.delete(picking.ids) { left in
            busy = false
            picking.on = false
            status = left == 0 ? "Deleted \(Self.snaps(n))." : "\(Self.snaps(left)) couldn't be deleted."
        }
    }
}

/// One snap, full size.
struct SnapshotPanel: View {
    @ObservedObject private var store = SnapStore.shared
    let snapID: UUID
    let done: () -> Void
    @State private var status: String?
    @State private var picture: UIImage?

    init(snapID: UUID, done: @escaping () -> Void) {
        self.snapID = snapID
        self.done = done
    }

    var body: some View {
        if let snap = store.snaps.first(where: { $0.id == snapID }) {
            Group {
                if let picture {
                    Image(uiImage: picture).resizable().scaledToFit()
                } else {
                    Theme.track.aspectRatio(16 / 9, contentMode: .fit)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 18))
            .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.white, lineWidth: 4))
            .task { picture = await store.picture(snap) }
            Text(snap.title).font(Theme.font(20, .black)).foregroundStyle(Theme.ink)
            ThemeButton(title: "Save to Photos", symbol: "square.and.arrow.down.fill", look: .main) {
                store.saveToPhotos([snap.id]) { result in
                    switch result {
                    case .noAccess: status = "Allow Photos for Jom Snap! in iPhone Settings, then try again."
                    case let .finished(_, failed): status = failed.isEmpty ? "Saved to Photos." : "That didn't save. Try again."
                    }
                }
            }
            if let picture {
                let image = Image(uiImage: picture)
                ShareLink(item: image, preview: SharePreview("Jom Snap!", image: image)) {
                    Label("Share", systemImage: "square.and.arrow.up.fill")
                        .font(Theme.font(19, .black)).foregroundStyle(Theme.ink)
                        .frame(maxWidth: .infinity, minHeight: 64)
                        .panel(radius: 28, depth: 5)
                }
            }
            ConfirmButton(title: "Delete") {
                store.delete([snap.id]) { left in
                    if left == 0 { done() } else { status = "That couldn't be deleted. Try again." }
                }
            }
            if let status {
                Text(status).font(Theme.font(15, .heavy)).foregroundStyle(Theme.ink)
                    .padding(10).background(Capsule().fill(Theme.sun))
            }
        }
    }
}

#if DEBUG
/// Screenshot demo only: letterboxes the app to another screen shape (for example the iPhone Duo's), so the
/// simulator can show how a layout fits a screen it doesn't have.
private struct DemoAspect: ViewModifier {
    @ViewBuilder
    func body(content: Content) -> some View {
        let a = CGFloat(ScreenshotDemo.aspect)
        if a > 0 {
            GeometryReader { g in
                let w = min(g.size.width, g.size.height * a)
                let h = min(g.size.height, g.size.width / a)
                content
                    .frame(width: w, height: h)
                    .clipped()
                    .position(x: g.size.width / 2, y: g.size.height / 2)
            }
            .background(Color.black)
            .ignoresSafeArea()
        } else {
            content
        }
    }
}
#endif
