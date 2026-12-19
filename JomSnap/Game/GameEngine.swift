import SwiftUI
import AVFoundation
import Photos

enum Phase: Equatable {
    case needsCamera, setup, menu, modeIntro, telegraph, live, snapshot, reveal, scoreboard, results

    var inRound: Bool { [Phase.modeIntro, .telegraph, .live, .snapshot, .reveal, .scoreboard].contains(self) }
}

/// Runs the whole game: onboarding, the five-beat round loop, judging and scoring.
/// All state lives on the main thread; the camera posts frames to it.
final class GameEngine: ObservableObject {
    static let shared = GameEngine()

    // Camera
    @Published private(set) var liveFrame: CGImage? {
        didSet {
            if let f = liveFrame, f.height > 0 {
                let a = CGFloat(f.width) / CGFloat(f.height)
                if abs(a - frameAspect) > 0.01 { frameAspect = a }
            }
        }
    }
    /// Width / height of the camera image (16:9 normally, 9:16 when rotated a quarter turn).
    @Published private(set) var frameAspect: CGFloat = 16.0 / 9.0
    @Published private(set) var lightLevel: Double = 1
    @Published private(set) var extraPeople = 0

    // Game state
    @Published private(set) var phase: Phase = .setup
    @Published private(set) var phaseStart: Double = CACurrentMediaTime()
    @Published private(set) var clock: Double = CACurrentMediaTime()
    @Published private(set) var players: [Player] = []
    @Published private(set) var items: [DrawItem] = []
    @Published private(set) var banner = ""
    @Published private(set) var hint = ""
    @Published private(set) var snapshot: Snapshot?
    @Published private(set) var snapshots: [Snapshot] = []
    @Published private(set) var isPaused = false
    @Published private(set) var flash: Double = 0
    @Published private(set) var scoreboardOrder: [Int] = []
    @Published private(set) var toast: String?
    @Published private(set) var round = 0
    @Published private(set) var totalRounds = 6
    @Published private(set) var readyDeadline: Double?
    /// Like a console dock: AirPlay on = TV mode (full body), AirPlay off = tabletop mode on the phone's screen.
    @Published var tvConnected = false {
        didSet { if oldValue != tvConnected { setTabletop(!tvConnected) } }
    }
    @Published var settings: GameSettings {
        didSet {
            settings.save()
            if (oldValue.camera != settings.camera || oldValue.mirrorView != settings.mirrorView || oldValue.cameraRotation != settings.cameraRotation), cameraStarted { camera.start(settings.camera, mirror: settings.mirrorView, rotation: settings.cameraRotation) }
        }
    }

    private(set) var mode: GameMode = BoxDodgeMode()
    private let camera = CameraManager()
    private let tracker = Tracker()
    private let judgeQueue = DispatchQueue(label: "jomsnap.judge", qos: .userInitiated)
    private let faceQueue = DispatchQueue(label: "jomsnap.faces", qos: .utility)
    private var timer: Timer?
    private var booted = false
    private var cameraStarted = false
    private var pausedAt: Double = 0
    private var holds: [String: (since: Double, fired: Bool)] = [:]
    private var faceBusy = false
    private var lastFaceScan: Double = 0
    private var firstReadyAt: Double?
    private var joinSince: Double?
    private var joinCenter: CGPoint?
    private var lastTickSecond = -1
    /// Bumped whenever in-flight judging becomes stale (timeout, redo, menu, new match),
    /// so a late Vision result can never score the wrong round or state.
    private var judgingGeneration = 0
    private var activeJudging: (generation: Int, mode: GameMode, settings: GameSettings, players: [Player], poses: [Int: Pose], image: CGImage)?
    /// Bumped on redoSetup so stale avatar results can't land on a new person reusing an ID.
    private var avatarGeneration = 0
    /// Tabletop/TV switch requested mid-round; applied once the round is over.
    private var pendingTabletop: Bool?
    /// The user's own camera/mirror/upper-body choices, saved on entering tabletop and restored on exit.
    private var preTabletop: (camera: CameraChoice, mirror: Bool, upperBodyOnly: Bool)?
    /// Aspect (width/height) of the screen showing the game, for menu cursor conversion.
    private var displayAspect: CGFloat = 16.0 / 9.0
    private var foregroundObserver: NSObjectProtocol?

    private init() {
        settings = GameSettings.load()
    }

    var elapsed: Double { max(0, clock - phaseStart) }

    var phaseDuration: Double {
        switch phase {
        case .modeIntro: return 3.0
        case .telegraph: return mode.telegraphDuration
        case .live: return mode.liveDuration
        case .reveal: return 3.5
        case .scoreboard: return 2.8
        default: return 0
        }
    }

    var progress: Double { phaseDuration > 0 ? min(1, elapsed / phaseDuration) : 0 }

    var activePlayers: [Player] { players.filter { !$0.isAway } }

    // MARK: - Boot

    func boot() {
        guard !booted else { return }
        booted = true
        UIApplication.shared.isIdleTimerDisabled = true
        _ = SoundFX.shared
        if settings.tabletop == tvConnected { setTabletop(!tvConnected) }
        camera.onFrame = { [weak self] image, poses, light, capturedAt, done in
            DispatchQueue.main.async {
                self?.ingest(image, poses, light, capturedAt: capturedAt)
                done()
            }
        }
        camera.onInterruption = { [weak self] interrupted in
            DispatchQueue.main.async { self?.cameraInterruption(interrupted) }
        }
        camera.onSessionError = { [weak self] in
            DispatchQueue.main.async {
                guard let self else { return }
                self.showToast("Camera hiccup — restarting it")
                if self.cameraStarted {
                    self.camera.start(self.settings.camera, mirror: self.settings.mirrorView,
                                      rotation: self.settings.cameraRotation)
                }
            }
        }
        // Granting camera access in Settings should recover without a relaunch.
        foregroundObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.willEnterForegroundNotification, object: nil, queue: .main
        ) { [weak self] _ in
            self?.checkCameraOnForeground()
        }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            startCamera()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { ok in
                DispatchQueue.main.async {
                    if ok { self.startCamera() } else { self.enter(.needsCamera) }
                }
            }
        default:
            enter(.needsCamera)
        }
        let t = Timer(timeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in self?.tick() }
        RunLoop.main.add(t, forMode: .common)
        timer = t
        if phase != .needsCamera { enter(.setup) }
    }

    private func startCamera() {
        cameraStarted = true
        camera.start(settings.camera, mirror: settings.mirrorView, rotation: settings.cameraRotation)
    }

    private func checkCameraOnForeground() {
        guard AVCaptureDevice.authorizationStatus(for: .video) == .authorized else { return }
        if phase == .needsCamera {
            startCamera()
            enter(.setup)
        } else if cameraStarted {
            camera.resume()
        }
    }

    private func cameraInterruption(_ interrupted: Bool) {
        if interrupted {
            if phase.inRound && phase != .snapshot && !isPaused {
                pause()
                showToast("Camera interrupted — paused")
            } else {
                showToast("Camera interrupted")
            }
        } else {
            showToast("Camera back")
            if cameraStarted { camera.resume() }
        }
    }

    // MARK: - Frames

    private func ingest(_ image: CGImage, _ poses: [Pose], _ light: Double?, capturedAt: Double) {
        // A frame that sat in a queue is not "now": drop it rather than judge stale poses.
        guard CACurrentMediaTime() - capturedAt <= 0.35 else { return }
        liveFrame = image
        if let light { lightLevel = light }
        tracker.update(poses: poses, now: capturedAt, allowNew: phase == .setup, maxTracks: 4,
                       allowFarRejoin: phase == .setup || phase == .scoreboard)
        extraPeople = tracker.unassigned.count
    }

    private func syncPlayers(now: Double) {
        var list = players
        if phase == .setup {
            tracker.prune(now: now, maxAge: 1.5)
            let ids = Set(tracker.tracks.keys)
            list.removeAll { !ids.contains($0.id) }
            for id in ids.sorted() where !list.contains(where: { $0.id == id }) {
                list.append(Player(id: id))
            }
            list.sort { $0.id < $1.id }
        }
        for i in list.indices {
            if let tr = tracker.tracks[list[i].id] {
                let fresh = now - tr.lastSeen < 0.5
                list[i].pose = fresh ? tr.pose : nil
                list[i].lastSeen = tr.lastSeen
                list[i].isAway = now - tr.lastSeen > 10
            } else {
                list[i].pose = nil
            }
        }
        players = list
    }

    // MARK: - Main loop

    private func tick() {
        let now = CACurrentMediaTime()
        clock = now
        syncPlayers(now: now)
        if flash > 0 { flash = max(0, flash - 0.06) }
        if let pending = pendingTabletop, !phase.inRound {
            pendingTabletop = nil
            applyTabletop(pending)
        }

        if isPaused {
            if anyFired(.handsUp, hold: 1.0) { resume() }
            return
        }
        if phase.inRound && phase != .snapshot && anyFired(.handsOnHead, hold: 1.0) {
            pause()
            return
        }
        if [Phase.reveal, .scoreboard, .modeIntro].contains(phase), let host = activePlayers.first, fired(.tPose, host, hold: 1.0) {
            skip()
            return
        }

        switch phase {
        case .needsCamera:
            banner = "Camera access needed"
        case .setup:
            updateSetup(now)
        case .modeIntro:
            if elapsed >= phaseDuration { startRound() }
        case .telegraph:
            mode.tick(phase: .telegraph, elapsed: elapsed, players: activePlayers)
            items = mode.items(phase: .telegraph, progress: progress)
            if elapsed >= phaseDuration {
                enter(.live)
                banner = mode.banner(phase: .live)
                if settings.announcer { SoundFX.shared.say("Go!") }
            }
        case .live:
            mode.tick(phase: .live, elapsed: elapsed, players: activePlayers)
            items = mode.items(phase: .live, progress: progress)
            let remaining = Int(ceil(phaseDuration - elapsed))
            if remaining != lastTickSecond && remaining <= 3 && remaining > 0 {
                lastTickSecond = remaining
                SoundFX.shared.tick()
            }
            if elapsed >= phaseDuration { takeSnapshot() }
        case .snapshot:
            if elapsed > 3, let ctx = activeJudging {
                // Judging is taking too long: score the frozen snapshot without outlines/faces,
                // and invalidate the late result so it can't land on a later round.
                activeJudging = nil
                judgingGeneration += 1
                finishJudging(outlines: [:], poses: ctx.poses, image: ctx.image,
                              mode: ctx.mode, settings: ctx.settings, players: ctx.players)
            }
        case .reveal:
            checkJoiners(now)
            if elapsed >= phaseDuration { showScoreboard() }
        case .scoreboard:
            checkJoiners(now)
            if elapsed >= phaseDuration { nextRound() }
        case .menu:
            updateMenu(now)
        case .results:
            if anyFired(.handsUp, hold: 1.5) { continueAfterResults() }
        }
    }

    private func enter(_ p: Phase) {
        if p != .reveal && p != .scoreboard {
            joinSince = nil
            joinCenter = nil
        }
        phase = p
        if !p.inRound, let pending = pendingTabletop {
            pendingTabletop = nil
            applyTabletop(pending)
        }
        phaseStart = CACurrentMediaTime()
        clock = phaseStart
        lastTickSecond = -1
    }

    // MARK: - Gestures

    private func fired(_ g: BodyGesture, _ p: Player, hold: Double) -> Bool {
        let key = "\(p.id)-\(g)"
        guard let pose = p.pose, Gestures.isActive(g, pose) else {
            holds[key] = nil
            return false
        }
        let state = holds[key] ?? (since: clock, fired: false)
        if !state.fired && clock - state.since >= hold {
            holds[key] = (since: state.since, fired: true)
            return true
        }
        holds[key] = state
        return false
    }

    private func anyFired(_ g: BodyGesture, hold: Double) -> Bool {
        var result = false
        for p in activePlayers where fired(g, p, hold: hold) { result = true }
        return result
    }

    /// How far (0...1) a player is through holding a gesture, for progress rings.
    func holdProgress(_ g: BodyGesture, player: Int, hold: Double) -> Double {
        guard let s = holds["\(player)-\(g)"], !s.fired else { return 0 }
        return min(1, (clock - s.since) / hold)
    }

    // MARK: - Onboarding

    private func updateSetup(_ now: Double) {
        banner = "Jom Snap!"
        for i in players.indices where !players[i].isReady {
            if fired(.handsUp, players[i], hold: 1.0) {
                players[i].isReady = true
                SoundFX.shared.good()
            }
        }
        if now - lastFaceScan > 0.35 && players.contains(where: { $0.avatarQuality < 1 }) { scanFaces(now) }
        if !photoBusy && photoCount < 5 && !players.isEmpty && now - lastPhotoAt > 3.0
            && players.contains(where: { $0.avatarQuality < 1.3 }) {
            takePortraitPhoto(now)
        }

        let readyCount = players.filter(\.isReady).count
        if readyCount > 0 {
            if firstReadyAt == nil { firstReadyAt = now }
        } else {
            firstReadyAt = nil
        }
        readyDeadline = firstReadyAt.map { $0 + 10 }

        // Hints, most important first.
        if lightLevel < 0.14 {
            hint = "It's too dark. Turn on a light, and face a window rather than standing against one."
        } else if players.isEmpty {
            hint = settings.tabletop
                ? "Tabletop mode: sit or stand about 1 to 1.5 m from the phone so your head, shoulders and arms fit."
                : "Step into the frame, about 2.5 to 3 m (8 to 10 ft) from the phone."
        } else if extraPeople > 0 && players.count >= 4 {
            hint = "Too many people! Only 4 can play. Extra players, please step out."
        } else if !settings.upperBodyOnly && players.contains(where: { $0.pose != nil && !($0.pose?.hasFeet ?? false) }) {
            hint = "Step back until your whole body, feet included, fits on screen."
        } else {
            hint = "Raise both hands to lock in!"
        }

        if !players.isEmpty && readyCount == players.count {
            lockPlayers()
        } else if let f = firstReadyAt, now - f > 10 {
            lockPlayers()
        }
    }

    private func scanFaces(_ now: Double) {
        guard !faceBusy, let image = liveFrame else { return }
        var poses: [Int: Pose] = [:]
        for p in players { if let pose = p.pose { poses[p.id] = pose } }
        guard !poses.isEmpty else { return }
        lastFaceScan = now
        faceBusy = true
        let generation = avatarGeneration
        faceQueue.async {
            let finds = VisionJobs.captureFaces(image: image, poses: poses)
            DispatchQueue.main.async {
                guard generation == self.avatarGeneration else { return }
                self.faceBusy = false
                for f in finds {
                    if let i = self.players.firstIndex(where: { $0.id == f.playerID }), f.quality > self.players[i].avatarQuality {
                        self.players[i].avatar = f.avatar
                        self.players[i].avatarQuality = f.quality
                    }
                }
            }
        }
    }

    // MARK: - Sharp portraits from a full-resolution still

    private var photoBusy = false
    private var photoCount = 0
    private var lastPhotoAt: Double = 0

    private func takePortraitPhoto(_ now: Double) {
        var poses: [Int: Pose] = [:]
        for p in players { if let pose = p.pose { poses[p.id] = pose } }
        guard !poses.isEmpty else { return }
        photoBusy = true
        photoCount += 1
        lastPhotoAt = now
        let va = frameAspect
        let generation = avatarGeneration
        camera.capturePhoto { [weak self] image in
            guard let self else { return }
            guard let image else {
                DispatchQueue.main.async {
                    if generation == self.avatarGeneration { self.photoBusy = false }
                }
                return
            }
            // The video is a centered crop of the photo; map each pose into photo coordinates.
            let pa = CGFloat(image.width) / CGFloat(max(1, image.height))
            func map(_ p: CGPoint) -> CGPoint {
                if pa < va { return CGPoint(x: p.x, y: 0.5 + (p.y - 0.5) * (pa / va)) }
                return CGPoint(x: 0.5 + (p.x - 0.5) * (va / pa), y: p.y)
            }
            var mapped: [Int: Pose] = [:]
            for (id, pose) in poses {
                var pts: [Joint: CGPoint] = [:]
                for (j, pt) in pose.points { pts[j] = map(pt) }
                mapped[id] = Pose(points: pts)
            }
            self.faceQueue.async {
                let finds = VisionJobs.captureFaces(image: image, poses: mapped)
                DispatchQueue.main.async {
                    guard generation == self.avatarGeneration else { return }
                    self.photoBusy = false
                    for f in finds {
                        // Photo portraits always beat video-frame ones.
                        let q = f.quality + 1
                        if let i = self.players.firstIndex(where: { $0.id == f.playerID }), q > self.players[i].avatarQuality {
                            self.players[i].avatar = f.avatar
                            self.players[i].avatarQuality = q
                        }
                    }
                }
            }
        }
    }

    /// Locks in the people in frame and starts a match. Also used by the phone's Start button.
    func lockPlayers() {
        guard phase == .setup else { return }
        players.removeAll { $0.pose == nil && CACurrentMediaTime() - $0.lastSeen > 2 }
        guard !players.isEmpty else { return }
        tracker.keepOnly(Set(players.map(\.id)))
        for i in players.indices { players[i].isReady = true }
        firstReadyAt = nil
        readyDeadline = nil
        SoundFX.shared.chime()
        openMenu()
    }

    // MARK: - Game menu (point with a raised hand, hold 1.5 s to pick)

    @Published private(set) var menuCursor: CGPoint?
    @Published private(set) var menuHover: Int?
    @Published private(set) var menuHoverProgress: Double = 0
    @Published private(set) var menuOwner: Int?
    /// Game picker, or the stage picker for Box Dodge.
    @Published private(set) var showingStages = false
    @Published private(set) var stage: BoxStage = .jellyPark
    private var menuHoverStart: Double = 0
    private var ownerActiveAt: Double = 0
    private var smoothCursor: CGPoint?

    func openMenu() {
        judgingGeneration += 1
        activeJudging = nil
        items = []
        snapshot = nil
        isPaused = false
        menuOwner = nil
        menuCursor = nil
        menuHover = nil
        menuHoverProgress = 0
        smoothCursor = nil
        showingStages = false
        banner = "Pick a game!"
        enter(.menu)
    }

    func openStages() {
        if phase != .menu { openMenu() }
        showingStages = true
        menuHover = nil
        menuHoverProgress = 0
        menuHoverStart = clock
    }

    func closeStages() {
        showingStages = false
        menuHover = nil
        menuHoverProgress = 0
    }

    func pick(stage: BoxStage) {
        self.stage = stage
        startMatch(.boxDodge)
    }

    private var menuCount: Int { showingStages ? BoxStage.allCases.count : ModeKind.allCases.count }

    private func pickTile(_ idx: Int) {
        SoundFX.shared.good()
        if showingStages {
            pick(stage: BoxStage.allCases[idx])
        } else if ModeKind.allCases[idx] == .boxDodge {
            openStages()
        } else {
            startMatch(ModeKind.allCases[idx])
        }
    }

    private func updateMenu(_ now: Double) {
        // T-pose on the stage screen goes back to the game list.
        if showingStages, let host = activePlayers.first, fired(.tPose, host, hold: 1.0) {
            closeStages()
            return
        }
        // One cursor: the first player to raise a hand controls the menu.
        if let o = menuOwner, let pose = players.first(where: { $0.id == o })?.pose, Gestures.activeWrist(pose) != nil {
            ownerActiveAt = now
        } else if menuOwner == nil || now - ownerActiveAt > 1.5 {
            menuOwner = activePlayers.first(where: { $0.pose.flatMap(Gestures.raisedWrist) != nil })?.id
            smoothCursor = nil
            if menuOwner != nil { ownerActiveAt = now }
        }
        guard let o = menuOwner, let pose = players.first(where: { $0.id == o })?.pose,
              let wrist = Gestures.activeWrist(pose), let target = Gestures.cursor(for: wrist, in: pose) else {
            if now - ownerActiveAt > 0.4 {
                menuCursor = nil
                menuHover = nil
                menuHoverProgress = 0
            }
            return
        }
        let prev = smoothCursor ?? target
        let c = CGPoint(x: prev.x + (target.x - prev.x) * 0.3, y: prev.y + (target.y - prev.y) * 0.3)
        smoothCursor = c
        // The cursor lives in camera-world coordinates; tiles and the drawn hand live on the
        // (possibly letterboxed) screen. Convert once so all three agree.
        let screen = screenPoint(forWorldPoint: c)
        menuCursor = screen
        let idx = MenuLayout.tileIndex(at: screen, count: menuCount)
        if idx != menuHover {
            menuHover = idx
            menuHoverStart = now
        }
        menuHoverProgress = idx == nil ? 0 : min(1, (now - menuHoverStart) / 1.5)
        if menuHoverProgress >= 1, let idx {
            menuHover = nil
            menuHoverProgress = 0
            menuHoverStart = now
            pickTile(idx)
        }
    }

    /// The game screen reports its size so menu coordinates can be letterbox-corrected.
    /// Only the screen actually showing the game (TV when connected, else phone) counts.
    func noteDisplaySize(_ size: CGSize, isTV: Bool) {
        guard isTV == tvConnected, size.width > 0, size.height > 0 else { return }
        displayAspect = size.width / size.height
    }

    /// Maps a normalized camera-world point to normalized screen coordinates,
    /// accounting for the letterbox bars when screen and camera aspects differ.
    private func screenPoint(forWorldPoint p: CGPoint) -> CGPoint {
        let a = max(0.2, frameAspect)
        let d = max(0.2, displayAspect)
        if a >= d {
            let h = d / a
            return CGPoint(x: p.x, y: (1 - h) / 2 + p.y * h)
        }
        let w = a / d
        return CGPoint(x: (1 - w) / 2 + p.x * w, y: p.y)
    }

    func redoSetup() {
        judgingGeneration += 1
        activeJudging = nil
        avatarGeneration += 1
        photoBusy = false
        faceBusy = false
        photoCount = 0
        lastPhotoAt = 0
        tracker.reset()
        players = []
        snapshots = []
        snapshot = nil
        items = []
        isPaused = false
        holds = [:]
        enter(.setup)
    }

    // MARK: - Match flow

    private(set) var lastKind: ModeKind = .boxDodge

    var modeTitle: String { mode.kind == .boxDodge ? "\(mode.kind.title): \(stage.title)" : mode.kind.title }

    func startMatch(_ kind: ModeKind? = nil) {
        judgingGeneration += 1
        activeJudging = nil
        if let kind { lastKind = kind }
        for i in players.indices {
            players[i].score = 0
            players[i].lastDelta = 0
            players[i].cleanStreak = 0
            players[i].doubleBonusNext = false
        }
        snapshots = []
        snapshot = nil
        round = 0
        totalRounds = settings.roundsPerMatch
        mode = lastKind.make()
        items = []
        banner = mode.kind.title
        enter(.modeIntro)
        if settings.announcer { SoundFX.shared.say("\(mode.kind.title)! Get ready!") }
    }

    private func startRound() {
        snapshot = nil
        let ctx = RoundContext(round: round, roundsInMode: totalRounds, players: activePlayers, settings: settings, stage: stage)
        mode.startRound(ctx)
        items = mode.items(phase: .telegraph, progress: 0)
        banner = mode.banner(phase: .telegraph)
        enter(.telegraph)
        SoundFX.shared.riser(duration: mode.telegraphDuration)
    }

    private func takeSnapshot() {
        guard let image = liveFrame else {
            // No frame ever arrived (camera failed): skip the round instead of sticking in .live.
            showToast("No camera frame — round skipped")
            nextRound()
            return
        }
        // Freeze shapes where they actually are now, so an early skip judges the photo taken.
        let freezeTime: Double
        switch phase {
        case .telegraph: freezeTime = elapsed
        case .live: freezeTime = mode.telegraphDuration + elapsed
        default: freezeTime = mode.telegraphDuration + mode.liveDuration
        }
        mode.setFreezeTime(freezeTime)
        enter(.snapshot)
        banner = mode.banner(phase: .frozen)
        flash = 1
        SoundFX.shared.shutter()
        var poses: [Int: Pose] = [:]
        for p in activePlayers { if let pose = p.pose { poses[p.id] = pose } }
        items = mode.items(phase: .frozen, progress: 1)
        snapshot = Snapshot(image: image, items: items, poses: poses, results: [:], title: "")
        let needsOutlines = mode.needsOutlines
        let needsFaces = mode.needsFaces
        let mode = self.mode
        let capturedSettings = settings
        let capturedPlayers = activePlayers
        judgingGeneration += 1
        let generation = judgingGeneration
        activeJudging = (generation: generation, mode: mode, settings: capturedSettings,
                         players: capturedPlayers, poses: poses, image: image)
        judgeQueue.async {
            let outlines = needsOutlines ? VisionJobs.personOutlines(image: image, poses: poses) : [:]
            let faces = needsFaces ? VisionJobs.readFaces(image: image, poses: poses) : [:]
            DispatchQueue.main.async {
                guard generation == self.judgingGeneration, self.activeJudging?.generation == generation else { return }
                self.activeJudging = nil
                if needsFaces { mode.setFaces(faces) }
                self.finishJudging(outlines: outlines, poses: poses, image: image,
                                   mode: mode, settings: capturedSettings, players: capturedPlayers)
            }
        }
    }

    private func finishJudging(outlines: [Int: [CGPoint]], poses: [Int: Pose], image: CGImage?,
                               mode: GameMode, settings: GameSettings, players capturedPlayers: [Player]) {
        guard let image else { nextRound(); return }
        var results = mode.judge(poses: poses, outlines: outlines, players: capturedPlayers, settings: settings)
        var anyHit = false
        for i in players.indices {
            let id = players[i].id
            guard var r = results[id] else { players[i].lastDelta = 0; continue }
            var bonus = r.bonus
            if bonus > 0 && players[i].doubleBonusNext {
                bonus *= 2
                r.note += " x2 streak!"
                players[i].doubleBonusNext = false
            }
            if r.streakEligible {
                if r.clean {
                    players[i].cleanStreak += 1
                    if players[i].cleanStreak >= 3 {
                        players[i].doubleBonusNext = true
                        players[i].cleanStreak = 0
                        r.note += " On fire!"
                    }
                } else {
                    players[i].cleanStreak = 0
                }
            }
            r.total = r.delta + bonus
            if r.total < 0 { anyHit = true }
            players[i].score = max(0, players[i].score + r.total)
            players[i].lastDelta = r.total
            results[id] = r
        }
        items = mode.items(phase: .frozen, progress: 1)
        let snap = Snapshot(image: image, items: items, poses: poses, results: results, title: "\(modeTitle) · Round \(round + 1)")
        snapshot = snap
        snapshots.append(snap)
        if snapshots.count > 30 { snapshots.removeFirst() }
        enter(.reveal)
        banner = ""
        if anyHit {
            SoundFX.shared.hit()
            if settings.announcer { SoundFX.shared.say(["Ouch!", "Oops!", "Gotcha!"].randomElement()!) }
        } else {
            SoundFX.shared.chime()
            if settings.announcer { SoundFX.shared.say("Clean!") }
        }
    }

    private func showScoreboard() {
        retireAwayPlayers(now: CACurrentMediaTime())
        scoreboardOrder = players.sorted { ($0.score - $0.lastDelta) > ($1.score - $1.lastDelta) }.map(\.id)
        enter(.scoreboard)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            withAnimation(.spring(response: 0.6, dampingFraction: 0.7)) {
                self.scoreboardOrder = self.players.sorted { $0.score > $1.score }.map(\.id)
            }
        }
    }

    private func nextRound() {
        round += 1
        if round >= totalRounds {
            endMatch()
        } else {
            startRound()
        }
    }

    // MARK: - Stage stars

    private static let starsKey = "JomSnap.stageStars"
    @Published private(set) var stageStars: [Int: Int] = {
        let raw = UserDefaults.standard.dictionary(forKey: GameEngine.starsKey) as? [String: Int] ?? [:]
        var out: [Int: Int] = [:]
        for (k, v) in raw { if let i = Int(k) { out[i] = v } }
        return out
    }()
    /// Stars earned in the match that just ended (Dodge & Grab only).
    @Published private(set) var lastStars: Int?

    private func rateMatch() -> Int {
        let best = players.map(\.score).max() ?? 0
        let perRound = Double(best) / Double(max(1, totalRounds))
        return perRound >= 7 ? 3 : (perRound >= 4 ? 2 : 1)
    }

    var nextStage: BoxStage? { BoxStage(rawValue: stage.rawValue + 1) }

    /// Both hands up on the results screen: next stage for Dodge & Grab, otherwise the game menu.
    func continueAfterResults() {
        if mode.kind == .boxDodge, let next = nextStage {
            pick(stage: next)
        } else {
            openMenu()
        }
    }

    func endMatch() {
        items = []
        snapshot = nil
        isPaused = false
        scoreboardOrder = players.sorted { $0.score > $1.score }.map(\.id)
        if mode.kind == .boxDodge {
            let stars = rateMatch()
            lastStars = stars
            if stars > (stageStars[stage.rawValue] ?? 0) {
                stageStars[stage.rawValue] = stars
                var raw: [String: Int] = [:]
                for (k, v) in stageStars { raw[String(k)] = v }
                UserDefaults.standard.set(raw, forKey: Self.starsKey)
            }
        } else {
            lastStars = nil
        }
        enter(.results)
        if let w = players.max(by: { $0.score < $1.score }) {
            SoundFX.shared.chime()
            if settings.announcer { SoundFX.shared.say("Player \(w.id + 1) wins!") }
        }
    }

    /// A player gone for 30 s+ at the scoreboard gives up their slot to a joiner.
    private func retireAwayPlayers(now: Double) {
        let retired = players.filter { $0.lastSeen > 0 && now - $0.lastSeen > 30 }
        guard !retired.isEmpty else { return }
        let ids = Set(retired.map(\.id))
        players.removeAll { ids.contains($0.id) }
        tracker.remove(ids)
        scoreboardOrder.removeAll { ids.contains($0) }
        showToast("\(retired.map(\.name).joined(separator: ", ")) left the game")
    }

    /// Someone who stands in frame for 3 seconds between rounds (reveal + scoreboard) gets a spot.
    /// The timer follows one person: it resets if they vanish or a different person takes the spot.
    private func checkJoiners(_ now: Double) {
        guard players.count < 4, let pose = tracker.unassigned.first else {
            joinSince = nil
            joinCenter = nil
            return
        }
        if let since = joinSince, let center = joinCenter,
           hypot(pose.center.x - center.x, pose.center.y - center.y) <= 0.18 {
            if now - since >= 3, let id = tracker.add(pose: pose, now: now, maxTracks: 4) {
                var p = Player(id: id)
                p.isReady = true
                players.append(p)
                players.sort { $0.id < $1.id }
                joinSince = nil
                joinCenter = nil
                showToast("\(p.name) joined!")
                SoundFX.shared.good()
            }
        } else {
            joinSince = now
            joinCenter = pose.center
        }
    }

    // MARK: - Host controls

    func pause() {
        guard phase.inRound, phase != .snapshot, !isPaused else { return }
        isPaused = true
        pausedAt = CACurrentMediaTime()
    }

    func resume() {
        guard isPaused else { return }
        isPaused = false
        phaseStart += CACurrentMediaTime() - pausedAt
    }

    /// Tabletop mode: game on the phone's front screen, back wide camera, mirrored, upper-body scoring.
    /// A switch requested mid-round waits until the round ends, so it can't change the game
    /// being judged; the user's own camera/mirror/upper-body choices survive the round trip.
    func setTabletop(_ on: Bool) {
        if on == settings.tabletop {
            pendingTabletop = nil
            return
        }
        if phase.inRound {
            pendingTabletop = on
            showToast(on ? "TV disconnected — tabletop after this round" : "TV connected — switching after this round")
            return
        }
        applyTabletop(on)
    }

    private func applyTabletop(_ on: Bool) {
        guard on != settings.tabletop else { return }
        var s = settings
        s.tabletop = on
        if on {
            preTabletop = (camera: s.camera, mirror: s.mirrorView, upperBodyOnly: s.upperBodyOnly)
            s.camera = .back
            s.mirrorView = true
            s.upperBodyOnly = true
        } else if let saved = preTabletop {
            s.camera = saved.camera
            s.mirrorView = saved.mirror
            s.upperBodyOnly = saved.upperBodyOnly
            preTabletop = nil
        } else {
            s.upperBodyOnly = false
        }
        settings = s
    }

    func togglePause() { isPaused ? resume() : pause() }

    func skip() {
        if isPaused { resume() }
        switch phase {
        case .menu: startMatch()
        case .modeIntro: startRound()
        case .reveal: showScoreboard()
        case .scoreboard: nextRound()
        case .telegraph, .live: takeSnapshot()
        default: break
        }
    }

    func showToast(_ text: String) {
        toast = text
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { if self.toast == text { self.toast = nil } }
    }

    // MARK: - Saving snapshots

    func deleteSnapshots(_ ids: Set<UUID>) {
        snapshots.removeAll { ids.contains($0.id) }
        if let s = snapshot, ids.contains(s.id) { snapshot = nil }
    }

    @MainActor
    func save(_ snap: Snapshot, completion: @escaping (Bool) -> Void) {
        let renderer = ImageRenderer(content: SnapshotCard(snapshot: snap, players: players, settings: settings).frame(width: 1280, height: 720))
        renderer.scale = 1
        guard let image = renderer.uiImage else { completion(false); return }
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
            guard status == .authorized || status == .limited else {
                DispatchQueue.main.async { completion(false) }
                return
            }
            PHPhotoLibrary.shared().performChanges({
                PHAssetChangeRequest.creationRequestForAsset(from: image)
            }, completionHandler: { ok, _ in
                DispatchQueue.main.async { completion(ok) }
            })
        }
    }

    @MainActor
    func renderImage(_ snap: Snapshot) -> UIImage? {
        let renderer = ImageRenderer(content: SnapshotCard(snapshot: snap, players: players, settings: settings).frame(width: 1280, height: 720))
        renderer.scale = 1
        return renderer.uiImage
    }
}
