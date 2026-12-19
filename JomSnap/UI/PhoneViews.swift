import SwiftUI

// Every phone screen uses the game's own look (sky gradient, white cards with a colored lip, chunky
// rounded type) instead of iOS lists and navigation bars. Kelvin asked for no iOS-style menus.

/// The phone screen. With a TV connected the phone is the remote; without one it shows the game.
struct PhoneRootView: View {
    @ObservedObject var engine: GameEngine
    @Environment(\.scenePhase) private var scenePhase
    @State private var panel: PanelPage?

    var body: some View {
        ZStack {
            if engine.tvConnected && !engine.settings.tabletop {
                // The TV shows the game. Keep the phone dark (saves battery and heat); tap for controls.
                Color.black.ignoresSafeArea()
                VStack(spacing: 8) {
                    Image(systemName: "tv").font(.system(size: 28))
                    Text("Playing on TV · tap for controls").font(Theme.font(15, .bold))
                }
                .foregroundStyle(Color.white.opacity(0.25))
                .contentShape(Rectangle())
                .onTapGesture { panel = .home }
                .onAppear { ScreenDimmer.dim() }
                .onDisappear { ScreenDimmer.restore() }
            } else {
                GameScreenView(engine: engine, isTV: false, boost: engine.settings.tabletop ? 1.25 : 1,
                               onPlayers: { panel = .players }, onGallery: { panel = .gallery })
                GearButton { panel = engine.phase == .title || engine.phase == .setup ? .settings : .home }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                    .padding(.top, 14)
                    .padding(.trailing, 20)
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
        .onChange(of: panel) { _, now in
            // Dim again when the controls close while the TV is playing.
            if now == nil && engine.tvConnected && !engine.settings.tabletop { ScreenDimmer.dim() }
        }
        .onChange(of: scenePhase) { _, now in
            if now == .active {
                // Back in front: dim again for TV play, and if camera permission was just
                // granted in Settings, carry on without making anyone restart the app.
                if panel == nil && engine.tvConnected && !engine.settings.tabletop { ScreenDimmer.dim() }
                if engine.phase == .needsCamera { engine.startFromTitle() }
            } else {
                // Leaving the app must never leave the whole phone at 2% brightness.
                ScreenDimmer.restore()
            }
        }
        .onAppear { ScreenDimmer.restoreLeftover() }
        .persistentSystemOverlays(.hidden)
    }
}

/// Round white gear button, the same everywhere.
struct GearButton: View {
    var symbol = "gearshape.fill"
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 24, weight: .black))
                .foregroundStyle(Theme.navy)
                .frame(width: 54, height: 54)
                .background(Circle().fill(Color.white).shadow(color: Theme.navy.opacity(0.4), radius: 0, x: 0, y: 5))
        }
        .buttonStyle(.plain)
    }
}

/// Turns the phone's brightness down while the TV is showing the game, and back up afterwards.
enum ScreenDimmer {
    private static var saved: CGFloat?
    /// Kept on disk too: if iOS kills the app while dimmed, the next launch can put
    /// the brightness back instead of leaving the phone nearly black.
    private static let savedKey = "JomSnap.savedBrightness"

    static func dim() {
        guard saved == nil, let screen = phoneScreen else { return }
        saved = screen.brightness
        UserDefaults.standard.set(Double(screen.brightness), forKey: savedKey)
        screen.brightness = 0.02
    }

    static func restore() {
        guard let b = saved, let screen = phoneScreen else { return }
        screen.brightness = b
        saved = nil
        UserDefaults.standard.removeObject(forKey: savedKey)
    }

    /// On launch: a saved value with nothing dimmed now means the last run died dimmed.
    static func restoreLeftover() {
        guard saved == nil, UserDefaults.standard.object(forKey: savedKey) != nil,
              let screen = phoneScreen else { return }
        screen.brightness = CGFloat(UserDefaults.standard.double(forKey: savedKey))
        UserDefaults.standard.removeObject(forKey: savedKey)
    }

    private static var phoneScreen: UIScreen? {
        UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
            .first { $0.session.role == .windowApplication }?.screen
    }
}

// MARK: - Panel pages (our own simple navigation, no iOS navigation bar)

enum PanelPage: Hashable {
    case home, settings, players, newPlayer, editPlayer(UUID), retake(UUID), gallery, snapshot(UUID)
}

struct PanelHost: View {
    @ObservedObject var engine: GameEngine
    let close: () -> Void
    @State private var stack: [PanelPage]

    init(engine: GameEngine, start: PanelPage, close: @escaping () -> Void) {
        self.engine = engine
        self.close = close
        _stack = State(initialValue: [start])
    }

    var body: some View {
        let page = stack.last ?? .home
        ThemeScreen(title: title(page), back: stack.count > 1 ? { stack.removeLast() } : nil, close: close) {
            content(page)
        }
        .animation(Theme.bounce, value: stack)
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
        }
    }

    @ViewBuilder private func content(_ p: PanelPage) -> some View {
        switch p {
        case .home: HomePanel(engine: engine, push: push, close: close)
        case .settings: SettingsPanel(engine: engine, push: push, close: close)
        case .players: PlayersPanel(engine: engine, push: push)
        case .newPlayer: CapturePanel(engine: engine, retakeID: nil, done: pop)
        case let .editPlayer(id): EditPlayerPanel(engine: engine, profileID: id, push: push, done: pop)
        case let .retake(id): CapturePanel(engine: engine, retakeID: id, done: pop)
        case .gallery: GalleryPanel(engine: engine, push: push)
        case let .snapshot(id): SnapshotPanel(engine: engine, snapshotID: id, done: pop)
        }
    }
}

// MARK: - Themed building blocks

/// Full-screen page: sky gradient, a big outlined title, round back and close buttons.
struct ThemeScreen<Content: View>: View {
    let title: String
    var back: (() -> Void)?
    var close: (() -> Void)?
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
            Theme.sky.ignoresSafeArea()
            VStack(spacing: 0) {
                HStack {
                    if let back {
                        GearButton(symbol: "arrowtriangle.backward.fill", action: back)
                    } else {
                        Color.clear.frame(width: 54, height: 54)
                    }
                    Spacer()
                    Text(title)
                        .font(Theme.font(34, .black)).foregroundStyle(.white)
                        .outlined(Theme.navy, width: 2.5)
                        .lineLimit(1).minimumScaleFactor(0.6)
                    Spacer()
                    if let close {
                        GearButton(symbol: "xmark", action: close)
                    } else {
                        Color.clear.frame(width: 54, height: 54)
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 12)
                .padding(.bottom, 8)
                ScrollView {
                    VStack(spacing: 30) { content() }
                        .padding(.horizontal, 16)
                        .padding(.top, 22)
                        .padding(.bottom, 40)
                        .frame(maxWidth: 720)
                        .frame(maxWidth: .infinity)
                }
                .defaultScrollAnchor(startAnchor)
            }
        }
    }
}

/// White card with a colored lip and a pill title sitting on its top edge.
struct ThemeCard<Content: View>: View {
    let title: String
    var color: Color = Theme.coral
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) { content() }
            .padding(.horizontal, 18).padding(.top, 22).padding(.bottom, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 26).fill(Color.white).shadow(color: color, radius: 0, x: 0, y: 7))
            .overlay(alignment: .topLeading) {
                Text(title)
                    .font(Theme.font(18, .black)).foregroundStyle(.white)
                    .outlined(Theme.navy.opacity(0.5), width: 1)
                    .padding(.horizontal, 14).padding(.vertical, 4)
                    .background(Capsule().fill(color).overlay(Capsule().stroke(Color.white, lineWidth: 3)))
                    .offset(x: 14, y: -16)
            }
    }
}

/// One line in a card: a label on the left and a control on the right, with a dashed divider.
struct ThemeRow<Control: View>: View {
    let label: String
    var detail: String?
    @ViewBuilder let control: () -> Control

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(label).font(Theme.font(18, .heavy)).foregroundStyle(Theme.navy)
                    if let detail {
                        Text(detail).font(Theme.font(13, .semibold)).foregroundStyle(Theme.navy.opacity(0.55))
                    }
                }
                Spacer(minLength: 8)
                control()
            }
            .padding(.vertical, 11)
            Line().stroke(Theme.navy.opacity(0.15), style: StrokeStyle(lineWidth: 2, dash: [5, 5])).frame(height: 2)
        }
    }

    private struct Line: Shape {
        func path(in r: CGRect) -> Path {
            var p = Path()
            p.move(to: CGPoint(x: 0, y: r.midY))
            p.addLine(to: CGPoint(x: r.maxX, y: r.midY))
            return p
        }
    }
}

struct ThemeToggle: View {
    @Binding var isOn: Bool

    var body: some View {
        ZStack(alignment: isOn ? .trailing : .leading) {
            Capsule().fill(isOn ? Theme.mint : Color(white: 0.8))
                .overlay(Capsule().stroke(Color.white, lineWidth: 3))
                .shadow(color: Theme.navy.opacity(0.3), radius: 0, x: 0, y: 3)
            Circle().fill(Color.white).padding(4)
        }
        .frame(width: 62, height: 36)
        .onTapGesture {
            withAnimation(Theme.bounce) { isOn.toggle() }
            SoundFX.shared.tick()
        }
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
                    .font(Theme.font(14, .heavy))
                    .foregroundStyle(on ? Color.white : Theme.navy)
                    .padding(.horizontal, 10).padding(.vertical, 6)
                    .background(Capsule().fill(on ? Theme.coral : Color.clear))
                    .onTapGesture {
                        withAnimation(Theme.bounce) { selection = o }
                        SoundFX.shared.tick()
                    }
            }
        }
        .padding(3)
        .background(Capsule().fill(Color(red: 0.93, green: 0.91, blue: 0.98)))
    }
}

/// Big chunky game button.
struct ThemeButton: View {
    let title: String
    var symbol: String?
    var color: Color = Theme.coral
    var textColor: Color = .white
    let action: () -> Void

    var body: some View {
        Button {
            SoundFX.shared.tick()
            action()
        } label: {
            HStack(spacing: 8) {
                if let symbol { Image(systemName: symbol) }
                Text(title).lineLimit(1).minimumScaleFactor(0.7)
            }
            .font(Theme.font(20, .black))
            .foregroundStyle(textColor)
            .padding(.horizontal, 18).padding(.vertical, 12)
            .frame(maxWidth: .infinity)
            .background(Capsule().fill(color).overlay(Capsule().stroke(Color.white, lineWidth: 3))
                .shadow(color: Theme.navy.opacity(0.35), radius: 0, x: 0, y: 5))
        }
        .buttonStyle(.plain)
    }
}

/// A destructive button that asks "Tap again" instead of popping up an iOS alert.
struct ConfirmButton: View {
    let title: String
    var symbol = "trash.fill"
    let action: () -> Void
    @State private var armed = false

    var body: some View {
        ThemeButton(title: armed ? "Tap again to confirm" : title, symbol: symbol,
                    color: armed ? Color(red: 0.9, green: 0.15, blue: 0.25) : Color.white,
                    textColor: armed ? .white : Color(red: 0.9, green: 0.15, blue: 0.25)) {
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

/// Small +/- stepper with the value in the middle.
struct ThemeStepper: View {
    let text: String
    let minus: () -> Void
    let plus: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            round("minus", minus)
            Text(text).font(Theme.font(18, .black)).foregroundStyle(Theme.navy).frame(minWidth: 44)
            round("plus", plus)
        }
    }

    private func round(_ s: String, _ a: @escaping () -> Void) -> some View {
        Image(systemName: s)
            .font(.system(size: 15, weight: .black)).foregroundStyle(.white)
            .frame(width: 34, height: 34)
            .background(Circle().fill(Theme.coral))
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
            .foregroundStyle(Theme.navy)
            .textInputAutocapitalization(.words)
            .padding(.horizontal, 18).padding(.vertical, 12)
            .background(Capsule().fill(Color.white).shadow(color: Theme.navy.opacity(0.3), radius: 0, x: 0, y: 4))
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
            .foregroundStyle(Theme.navy)
            .padding(.horizontal, 14).padding(.vertical, 8)
            .background(Capsule().fill(Color.white).shadow(color: Theme.navy.opacity(0.3), radius: 0, x: 0, y: 3))
            .overlay(Capsule().stroke(typing ? Theme.coral : Color.clear, lineWidth: 3))
            .onTapGesture { typing = true }
            if typing {
                Image(systemName: "checkmark")
                    .font(.system(size: 15, weight: .black)).foregroundStyle(.white)
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(Theme.mint))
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
            .font(Theme.font(14, .semibold))
            .foregroundStyle(Theme.navy.opacity(0.65))
            .padding(.vertical, 10)
            .fixedSize(horizontal: false, vertical: true)
    }
}

// MARK: - Home (controls)

struct HomePanel: View {
    @ObservedObject var engine: GameEngine
    let push: (PanelPage) -> Void
    let close: () -> Void

    var body: some View {
        ThemeCard(title: "Game", color: Theme.coral) {
            ThemeNote(text: statusText)
            VStack(spacing: 12) { gameButtons }.padding(.bottom, 12)
        }
        if engine.phase == .identify && !engine.players.isEmpty && !ProfileStore.shared.profiles.isEmpty {
            WhosWhoCard(engine: engine)
        }
        ThemeCard(title: "More", color: Theme.mint) {
            ThemeRow(label: "Players & priority", detail: "\(ProfileStore.shared.profiles.count) saved") { chevron }
                .contentShape(Rectangle()).onTapGesture { push(.players) }
            ThemeRow(label: "Snapshots", detail: "\(engine.snapshots.count) this match") { chevron }
                .contentShape(Rectangle()).onTapGesture { push(.gallery) }
            ThemeRow(label: "Settings") { chevron }
                .contentShape(Rectangle()).onTapGesture { push(.settings) }
        }
    }

    private var chevron: some View {
        Image(systemName: "arrowtriangle.forward.fill").foregroundStyle(Theme.navy)
    }

    @ViewBuilder private var gameButtons: some View {
        switch engine.phase {
        case .title:
            ThemeButton(title: "Start", symbol: "play.fill", color: Color(red: 0.1, green: 0.75, blue: 0.4)) {
                engine.startFromTitle()
                close()
            }
        case .identify:
            ThemeButton(title: "Let's play!", symbol: "lock.fill", color: Color(red: 0.1, green: 0.75, blue: 0.4)) {
                engine.lockPlayers()
                close()
            }
            .disabled(engine.identifyTeam.isEmpty)
            ThemeButton(title: "New player", symbol: "person.crop.circle.badge.plus", color: Theme.sun, textColor: Theme.navy) { push(.newPlayer) }
            ThemeButton(title: "Back to title", symbol: "house.fill", color: Theme.navy.opacity(0.7)) { engine.goToTitle() }
        case .setup:
            GamePickerGrid(engine: engine, picked: close)
            ThemeButton(title: "Change players", symbol: "person.2.fill", color: Theme.sun, textColor: Theme.navy) { engine.changePlayers() }
            ThemeButton(title: "Back to title", symbol: "house.fill", color: Theme.navy.opacity(0.7)) { engine.goToTitle() }
        case .results:
            ThemeButton(title: "Play again", symbol: "arrow.clockwise") { engine.startMatch(); close() }
            if let next = engine.nextStage {
                ThemeButton(title: "Next stage: \(next.title)", symbol: "star.fill", color: Theme.sun, textColor: Theme.navy) {
                    engine.pick(stage: next)
                    close()
                }
            }
            ThemeButton(title: "Pick another game", symbol: "square.grid.2x2.fill", color: Theme.mint, textColor: Theme.navy) { engine.openMenu() }
            ThemeButton(title: "Change players", symbol: "person.2.fill", color: Theme.sun, textColor: Theme.navy) { engine.changePlayers() }
            ThemeButton(title: "Back to title", symbol: "house.fill", color: Theme.navy.opacity(0.7)) { engine.goToTitle() }
        case .needsCamera:
            ThemeButton(title: "Open iPhone Settings", symbol: "camera.fill") {
                if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
            }
        default:
            ThemeButton(title: engine.isPaused ? "Resume" : "Pause", symbol: engine.isPaused ? "play.fill" : "pause.fill") { engine.togglePause() }
            ThemeButton(title: "Skip ahead", symbol: "forward.fill", color: Theme.sun, textColor: Theme.navy) { engine.skip() }
            ConfirmButton(title: "End match", symbol: "flag.checkered") { engine.endMatch() }
            // Mid-round, one stray tap shouldn't throw the match away.
            ConfirmButton(title: "Pick another game", symbol: "square.grid.2x2.fill") { engine.openMenu() }
            ConfirmButton(title: "Back to title", symbol: "house.fill") { engine.goToTitle() }
        }
    }

    private var statusText: String {
        switch engine.phase {
        case .needsCamera: return "Camera access is off."
        case .title: return "Tap Start to turn on the camera."
        case .identify:
            let team = engine.identifyTeam
            return team.isEmpty
                ? "Who's playing? Stand in front of the camera and look at it. Only saved players can play: add anyone new with New player first."
                : "Found: \(GameEngine.joined(team.map(\.name))). Let's play! locks them in. Anyone not found stays out."
        case .setup:
            return "Players: \(GameEngine.joined(engine.players.map(\.name))). Nobody else can join until Change players. P1 picks a game with their hand, or tap one here."
        case .results: return "Match over."
        default: return "Round \(engine.round + 1) of \(engine.totalRounds)"
        }
    }
}

/// Every game as a tappable tile, for picking from the phone. A game opens its stages (on the phone and on the
/// big screen); a stage starts the match.
struct GamePickerGrid: View {
    @ObservedObject var engine: GameEngine
    let picked: () -> Void

    var body: some View {
        if engine.showingStages {
            stageList
        } else {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 10)], spacing: 10) {
                ForEach(MenuPages.all, id: \.self) { t in
                    tile(t)
                }
            }
        }
    }

    private func tile(_ t: MenuTile) -> some View {
        let title: String, colors: [Color], art: String
        switch t {
        case let .mode(k):
            title = k.title
            art = k.art
            colors = k.colors
        case .party:
            title = "Party Mode"
            art = "TileParty"
            colors = [Theme.sun, Theme.coral]
        }
        return VStack(spacing: 6) {
            Image(art).resizable().interpolation(.high).scaledToFit().frame(width: 44, height: 44)
            Text(title).font(Theme.font(15, .black)).lineLimit(1).minimumScaleFactor(0.6)
        }
        .foregroundStyle(.white)
        .padding(.vertical, 10).padding(.horizontal, 6)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 20).fill(LinearGradient(colors: colors, startPoint: .top, endPoint: .bottom))
            .overlay(RoundedRectangle(cornerRadius: 20).stroke(Color.white, lineWidth: 3)))
        .onTapGesture {
            SoundFX.shared.good()
            engine.choose(t)
            // A game shows its stages first; Party mode starts straight away.
            if case .party = t { picked() }
        }
    }

    private var stageList: some View {
        VStack(spacing: 10) {
            Text("\(engine.stagesFor.title): pick a stage")
                .font(Theme.font(18, .black)).foregroundStyle(Theme.navy)
                .frame(maxWidth: .infinity, alignment: .leading)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 10)], spacing: 10) {
                ForEach(GameStage.all(engine.stagesFor)) { st in
                    stageTile(st)
                }
            }
            ThemeButton(title: "All games", symbol: "chevron.backward", color: Theme.navy.opacity(0.7)) { engine.closeStages() }
        }
    }

    private func stageTile(_ st: GameStage) -> some View {
        let earned = engine.stars(st)
        return VStack(spacing: 4) {
            Image(st.art).resizable().interpolation(.high).scaledToFit().frame(width: 40, height: 40)
            Text("\(st.number). \(st.title)").font(Theme.font(14, .black)).lineLimit(1).minimumScaleFactor(0.6)
            HStack(spacing: 2) {
                ForEach(0..<3, id: \.self) { k in
                    Image(systemName: "star.fill").foregroundStyle(k < earned ? Theme.sun : Color.white.opacity(0.45))
                }
            }
            .font(.system(size: 12, weight: .black))
        }
        .foregroundStyle(.white)
        .padding(.vertical, 10).padding(.horizontal, 6)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 20).fill(LinearGradient(colors: st.colors, startPoint: .top, endPoint: .bottom))
            .overlay(RoundedRectangle(cornerRadius: 20).stroke(Color.white, lineWidth: 3)))
        .onTapGesture {
            SoundFX.shared.good()
            engine.pick(stage: st)
            picked()
        }
    }
}

/// Fix who's who by hand on "Who's playing?": tap a person to cycle through the saved players (and "Not playing").
struct WhosWhoCard: View {
    @ObservedObject var engine: GameEngine
    @ObservedObject private var store = ProfileStore.shared

    var body: some View {
        ThemeCard(title: "Who's who", color: Theme.sun) {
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
        ThemeCard(title: "Game", color: Theme.coral) {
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
        ThemeCard(title: "Camera", color: Color(red: 0.25, green: 0.65, blue: 1)) {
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
            ThemeCard(title: "Tabletop", color: Color(red: 0.6, green: 0.36, blue: 1)) {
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
            ThemeCard(title: "TV", color: Color(red: 0.6, green: 0.36, blue: 1)) {
                ThemeRow(label: "TV delay", detail: "Shifts warnings to match the TV") {
                    ThemeStepper(text: String(format: "%.1f s", engine.settings.tvDelay),
                                 minus: { engine.settings.tvDelay = max(0, (engine.settings.tvDelay - 0.1) * 10).rounded() / 10 },
                                 plus: { engine.settings.tvDelay = min(1.5, (engine.settings.tvDelay + 0.1) * 10).rounded() / 10 })
                }
            }
        }
        ThemeCard(title: "Players", color: Theme.mint) {
            ThemeRow(label: "Players & priority", detail: "\(ProfileStore.shared.profiles.count) saved") {
                Image(systemName: "arrowtriangle.forward.fill").foregroundStyle(Theme.navy)
            }
            .contentShape(Rectangle()).onTapGesture { push(.players) }
            if engine.phase != .title {
                if engine.phase.inRound {
                    ConfirmButton(title: "Back to title screen", symbol: "house.fill") { engine.goToTitle(); close() }
                } else {
                    ThemeRow(label: "Back to title screen") {
                        Image(systemName: "house.fill").foregroundStyle(Theme.navy)
                    }
                    .contentShape(Rectangle()).onTapGesture { engine.goToTitle(); close() }
                }
            }
        }
        ThemeCard(title: "How to play", color: Theme.sun) {
            ThemeNote(text: "P1 (the highest on the players list who is in frame) runs the game. On the staging and results screens, hold your right hand on a tile or an arrow to pick it (3 seconds to start with; type another time under Hold to pick, like 1.5). Between rounds, P1 crosses their forearms in an X for 2 seconds to pause, or holds a T-pose to skip. After a pause, anyone raises both hands to carry on.")
            ThemeNote(text: "Music: CC0 tracks from OpenGameArt.org by cynicmusic, CleytonKauffman, Zane Little Music, Of Far Different Nature, Juhani Junkala and celestialghost8. Art: CC0 3D models by Kenney (kenney.nl).")
            ThemeNote(text: "Privacy: all camera processing stays on this iPhone. Saved players (name, picture and face signatures) stay on this iPhone and can be deleted any time. Snapshots are saved only when you tap Save.")
        }
        CrashLogCard()
    }
}

/// The game's own log (`Diagnostics`): when it last crashed, where the log is, and a button to send it.
struct CrashLogCard: View {
    var body: some View {
        ThemeCard(title: "Crash log", color: Color(red: 0.55, green: 0.6, blue: 0.75)) {
            ThemeRow(label: "Last crash", detail: "The log is also in the Files app, in a Logs folder") {
                Text(Diagnostics.lastCrashText)
                    .font(Theme.font(16, .heavy)).foregroundStyle(Theme.navy)
            }
            ThemeNote(text: "If the game ever closes by itself, open it again and share the log here. It lists what the game was doing (screens, turning and folding the phone, camera, sound), never names or pictures.")
            ShareLink(items: Diagnostics.files) {
                Label("Share log", systemImage: "square.and.arrow.up.fill")
                    .font(Theme.font(20, .black)).foregroundStyle(.white)
                    .padding(.vertical, 12).frame(maxWidth: .infinity)
                    .background(Capsule().fill(Color(red: 0.25, green: 0.65, blue: 1))
                        .overlay(Capsule().stroke(Color.white, lineWidth: 3))
                        .shadow(color: Theme.navy.opacity(0.35), radius: 0, x: 0, y: 5))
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
            .background(RoundedRectangle(cornerRadius: 20).fill(Color.white.opacity(0.9)))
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
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, minHeight: 190)
                .background(RoundedRectangle(cornerRadius: 26).stroke(Color.white, style: StrokeStyle(lineWidth: 4, dash: [12, 8])))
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
            Text(profile.name).font(Theme.font(20, .black)).foregroundStyle(Theme.navy).lineLimit(1)
            // Players saved from a game by older versions kept their small in-game face; ask for a proper photo.
            if (ProfileStore.shared.image(for: profile)?.width ?? 0) < 512 {
                Text("Tap to retake photo")
                    .font(Theme.font(12, .black)).foregroundStyle(Theme.coral)
                    .padding(.bottom, 12)
            } else {
                Text(playing ? "Playing now" : "Drag to reorder")
                    .font(Theme.font(12, .bold)).foregroundStyle(Theme.navy.opacity(0.5))
                    .padding(.bottom, 12)
            }
        }
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 26).fill(Color.white).shadow(color: profile.color, radius: 0, x: 0, y: 7))
        .overlay(alignment: .topLeading) {
            ZStack {
                // A plain number for everyone: a crown on #1 read as "the winner" (Kelvin, 2026-12-11).
                Circle().fill(Color(red: 0.93, green: 0.91, blue: 0.98))
                Text("\(rank)").font(Theme.font(16, .black)).foregroundStyle(Theme.navy)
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
            ThemeButton(title: "Take a new photo", symbol: "camera.fill", color: Color(red: 0.25, green: 0.65, blue: 1)) { push(.retake(p.id)) }
            ThemeButton(title: "Save", symbol: "checkmark", color: Theme.mint, textColor: Theme.navy) { save(); done() }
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
                    Text("\(c)").font(Theme.font(120, .black)).foregroundStyle(.white).outlined(Theme.navy, width: 4)
                }
            }
        }
        .frame(width: 280, height: 280)
        .clipShape(Circle())
        .overlay(Circle().stroke(Color.white, lineWidth: 8))
        .shadow(color: Theme.navy.opacity(0.4), radius: 0, x: 0, y: 8)

        Text(guide)
            .font(Theme.font(17, .heavy)).foregroundStyle(.white)
            .outlined(Theme.navy.opacity(0.5), width: 1)
            .multilineTextAlignment(.center)
        if let message {
            Text(message).font(Theme.font(16, .heavy)).foregroundStyle(Theme.navy)
                .padding(12).background(Capsule().fill(Theme.sun))
        }
        if engine.liveFrame == nil {
            Text("The camera is off. Tap Start on the title screen first, then come back here.")
                .font(Theme.font(15, .heavy)).foregroundStyle(Theme.navy)
                .padding(12).background(RoundedRectangle(cornerRadius: 16).fill(Color.white))
        }
        if retakeID == nil {
            ThemeField(placeholder: "Name", text: $name)
        }
        if shot == nil {
            ThemeButton(title: "Take picture", symbol: "camera.fill") { startCountdown() }
                .disabled(busy || countdown != nil || engine.liveFrame == nil)
        } else {
            HStack(spacing: 12) {
                ThemeButton(title: "Retake", symbol: "arrow.clockwise", color: .white, textColor: Theme.navy) {
                    shot = nil
                    message = nil
                }
                ThemeButton(title: "Save", symbol: "checkmark", color: Theme.mint, textColor: Theme.navy) { save() }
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
            Theme.navy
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

struct GalleryPanel: View {
    @ObservedObject var engine: GameEngine
    let push: (PanelPage) -> Void

    var body: some View {
        if engine.snapshots.isEmpty {
            ThemeNote(text: "No snapshots yet. Play a game and they show up here.")
                .padding(.horizontal, 14)
                .background(RoundedRectangle(cornerRadius: 20).fill(Color.white.opacity(0.9)))
        }
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 14)], spacing: 14) {
            ForEach(engine.snapshots.reversed()) { s in
                SnapshotCard(snapshot: s, players: engine.players, settings: engine.settings)
                    .clipShape(RoundedRectangle(cornerRadius: 18))
                    .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.white, lineWidth: 4))
                    .onTapGesture { push(.snapshot(s.id)) }
            }
        }
        if !engine.snapshots.isEmpty {
            ConfirmButton(title: "Delete all snapshots") { engine.deleteSnapshots(Set(engine.snapshots.map(\.id))) }
        }
    }
}

struct SnapshotPanel: View {
    @ObservedObject var engine: GameEngine
    let snapshotID: UUID
    let done: () -> Void
    @State private var status: String?
    @State private var rendered: UIImage?

    var body: some View {
        if let snapshot = engine.snapshots.first(where: { $0.id == snapshotID }) {
            SnapshotCard(snapshot: snapshot, players: engine.players, settings: engine.settings)
                .clipShape(RoundedRectangle(cornerRadius: 18))
                .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.white, lineWidth: 4))
                .onAppear { rendered = engine.renderImage(snapshot) }
            Text(snapshot.title).font(Theme.font(20, .black)).foregroundStyle(.white).outlined(Theme.navy, width: 1.5)
            ThemeButton(title: "Save to Photos", symbol: "square.and.arrow.down.fill", color: Theme.mint, textColor: Theme.navy) {
                engine.save(snapshot) { ok in status = ok ? "Saved to Photos." : "Couldn't save. Check Photos access in iPhone Settings." }
            }
            if let img = rendered {
                let image = Image(uiImage: img)
                ShareLink(item: image, preview: SharePreview("Jom Snap!", image: image)) {
                    Label("Share", systemImage: "square.and.arrow.up.fill")
                        .font(Theme.font(20, .black)).foregroundStyle(.white)
                        .padding(.vertical, 12).frame(maxWidth: .infinity)
                        .background(Capsule().fill(Color(red: 0.25, green: 0.65, blue: 1)).overlay(Capsule().stroke(Color.white, lineWidth: 3)))
                }
            }
            ConfirmButton(title: "Delete") {
                engine.deleteSnapshots([snapshot.id])
                done()
            }
            if let status {
                Text(status).font(Theme.font(15, .heavy)).foregroundStyle(Theme.navy)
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
