import SwiftUI
import AVFoundation
import Photos
import Vision

/// `title`: the start screen (camera off). `identify` is "Who's playing?": the live camera, and each person
/// in frame matched to a saved player by face. Only saved players can play (Kelvin). Leaving it locks the
/// players. `setup` is the game picker over the live camera, with the players locked: nobody new joins until
/// "Change players" goes back to `identify`.
enum Phase: Equatable {
    case needsCamera, title, identify, setup, modeIntro, telegraph, live, snapshot, reveal, scoreboard, results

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
                if abs(a - frameAspect) > 0.01 {
                    frameAspect = a
                    Diagnostics.log("Camera picture is now \(f.width)x\(f.height)")
                }
            }
        }
    }
    /// Width / height of the camera image (16:9 normally, 9:16 when rotated a quarter turn).
    @Published private(set) var frameAspect: CGFloat = 16.0 / 9.0
    @Published private(set) var lightLevel: Double = 1

    // Game state
    @Published private(set) var phase: Phase = .title
    @Published private(set) var phaseStart: Double = CACurrentMediaTime()
    @Published private(set) var clock: Double = CACurrentMediaTime()
    @Published private(set) var players: [Player] = []
    @Published private(set) var items: [DrawItem] = []
    @Published private(set) var banner = "" {
        didSet { if banner != oldValue { bannerAt = CACurrentMediaTime() } }
    }
    /// When the banner last changed. While playing, a banner says its piece and then gets out of the way.
    private(set) var bannerAt: Double = 0
    @Published private(set) var hint = ""
    @Published private(set) var snapshot: Snapshot?
    @Published private(set) var snapshots: [Snapshot] = []
    @Published private(set) var isPaused = false
    /// When the last snapshot was taken (CACurrentMediaTime), for the SNAP! shutter and word.
    @Published private(set) var snapAt: Double = -100
    @Published private(set) var scoreboardOrder: [Int] = []
    @Published private(set) var toast: String?
    @Published private(set) var round = 0
    @Published private(set) var totalRounds = 6
    /// Like a console dock: AirPlay on = TV mode (full body), AirPlay off = tabletop mode on the phone's screen.
    @Published var tvConnected = false {
        didSet {
            guard oldValue != tvConnected else { return }
            Diagnostics.log(tvConnected ? "TV mode (game on the TV)" : "Tabletop mode (game on the phone)")
            setTabletop(!tvConnected)
        }
    }
    @Published var settings: GameSettings {
        didSet {
            settings.save()
            if oldValue.tabletopOrientation != settings.tabletopOrientation { DispatchQueue.main.async { OrientationLock.refresh() } }
            if (oldValue.camera != settings.camera || oldValue.mirrorView != settings.mirrorView || oldValue.cameraRotation != settings.cameraRotation), cameraStarted {
                camera.start(settings.camera, mirror: settings.mirrorView, rotation: settings.cameraRotation)
                expectFrames()
            }
        }
    }

    private(set) var mode: GameMode = BoxDodgeMode()
    private let camera = CameraManager()
    private let tracker = Tracker()
    private let judgeQueue = DispatchQueue(label: "jomsnap.judge", qos: .userInitiated)
    /// Finding bodies in camera frames runs here, off the main thread; one frame at a time, and
    /// frames that arrive while it is busy are dropped rather than queued up stale.
    private let poseQueue = DispatchQueue(label: "jomsnap.poses", qos: .userInteractive)
    private let poseRequest = VNDetectHumanBodyPoseRequest()
    private var poseBusy = false
    private var frameCount = 0
    private let faceQueue = DispatchQueue(label: "jomsnap.faces", qos: .utility)
    private var timer: Timer?
    private var booted = false
    private var cameraStarted = false
    private var pausedAt: Double = 0
    private var holds: [String: (since: Double, fired: Bool)] = [:]
    private var faceBusy = false
    private var lastFaceScan: Double = 0
    /// Someone is so close that the camera sees their face but too little body to track (see `checkTooClose`).
    @Published private(set) var faceTooClose = false
    private var closeBusy = false
    private var lastCloseCheck: Double = 0
    /// The last "o" of "Joooom" that played its note, so each new one plays once.
    private var lastJomStep = -1
    /// Statue Tag: whether the music was last stopped for a freeze.
    private var musicFrozen = false
    private var judging = false
    /// Goes up whenever a round's judging is thrown away (menu, new players, new match...), so a slow
    /// judging pass that finishes afterwards can't score a round nobody is playing any more.
    private var judgingGeneration = 0
    /// What the snapshot being judged was captured with, so the points come from that round's game,
    /// players and settings even if something changes while judging runs. Nil once it has finished:
    /// whichever of the judging pass and the 3-second timeout gets there first uses it up.
    private var pendingJudging: JudgingContext?
    /// Goes up whenever the people on "Who's playing?" change under the face checks, so a face found
    /// for someone who has left (or whose slot number now means someone else) is thrown away.
    private var faceGeneration = 0
    /// When the last camera frame we accepted was captured (CACurrentMediaTime). Frames that arrive
    /// too old are dropped in `ingest`, so this also says whether the camera picture is still alive.
    private var lastFrameAt: Double = 0
    /// The lost-camera watchdog waits until this time after a round starts or the game resumes, so the
    /// camera gets a moment to deliver its first frame before anyone calls it lost.
    private var frameGraceUntil: Double = 0
    /// When the current match started, so the winner and the stars only count players who were
    /// actually seen during it (someone who walked off long ago keeps their slot, just not the crown).
    private var matchStartedAt: Double = 0
    /// The camera, mirror and upper-body choices from before tabletop mode forced its own, put back
    /// when the TV comes back. Kept in memory only: across a relaunch there is nothing to put back.
    private var preTabletop: (camera: CameraChoice, mirror: Bool, upperBody: Bool)?
    /// A tabletop/TV switch asked for mid-round, applied when the round reaches a calm screen, so the
    /// camera and scoring don't change under the players while they are dodging.
    private var pendingTabletop: Bool?

    /// Everything one snapshot's judging needs, captured when the shutter fell.
    private struct JudgingContext {
        let generation: Int
        let mode: GameMode
        let settings: GameSettings
        /// The players as they were at the snap: who `judge` scores. Points are then added to the
        /// live players with the same slot numbers.
        let players: [Player]
        let poses: [Int: Pose]
        let image: CGImage
        let round: Int
        let title: String
    }

    private init() {
        settings = GameSettings.load()
    }

    /// Never negative: resuming shifts `phaseStart`, and a clock read just before that must not
    /// hand a game a negative time.
    var elapsed: Double { max(0, clock - phaseStart) }

    var phaseDuration: Double {
        switch phase {
        case .modeIntro: return 9.0
        case .telegraph: return mode.telegraphDuration
        case .live: return mode.liveDuration
        case .reveal: return 3.0
        // Long enough to read what each player touched and what it was worth (Kelvin, 2026-12-11).
        case .scoreboard: return 4.5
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
        camera.onFrame = { [weak self] image, capturedAt in
            self?.frameArrived(image, capturedAt: capturedAt)
        }
        // A phone call or another app taking the camera pauses the round instead of freezing it;
        // when the camera comes back the session restarts and the players resume when ready.
        camera.onInterruption = { [weak self] ended in
            DispatchQueue.main.async { self?.cameraInterruption(ended: ended) }
        }
        camera.onRuntimeError = { [weak self] in
            DispatchQueue.main.async { self?.cameraRuntimeError() }
        }
        // Heat guard: the phone's thermal state, plus the camera's own pressure reading.
        camera.onPressure = { [weak self] level in
            DispatchQueue.main.async {
                self?.cameraPressure = level == .critical || level == .shutdown ? 2 : (level == .serious ? 1 : 0)
                self?.updateHeat()
            }
        }
        NotificationCenter.default.addObserver(forName: ProcessInfo.thermalStateDidChangeNotification, object: nil,
                                               queue: .main) { [weak self] _ in self?.updateHeat() }
        updateHeat()
        let t = Timer(timeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in self?.tick() }
        RunLoop.main.add(t, forMode: .common)
        timer = t
        // Load the face model now, off the main thread, so the first face check doesn't wait for it.
        DispatchQueue.global(qos: .utility).async { _ = FaceRecognizer.shared.isAvailable }
        // The camera stays off on the title screen; Start turns it on.
        enter(.title)
        #if DEBUG
        startScreenshotDemo()
        #endif
    }

    /// The title screen's Start button: ultra-wide camera on, then the staging screen.
    func startFromTitle() {
        guard phase == .title || phase == .needsCamera else { return }
        SoundFX.shared.good()
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            if startCamera() { startIdentify() }
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { ok in
                DispatchQueue.main.async {
                    if ok {
                        if self.startCamera() { self.startIdentify() }
                    } else {
                        self.enter(.needsCamera)
                    }
                }
            }
        default:
            enter(.needsCamera)
        }
    }

    /// Back to the title screen, with the camera off.
    func goToTitle() {
        isPaused = false
        items = []
        snapshot = nil
        tracker.reset()
        players = []
        refindLooks = [:]
        invalidateJudging()
        invalidateFaceWork()
        lockCount += 1
        camera.stop()
        cameraStarted = false
        // The title screen doesn't need the screen kept awake; starting again turns that back on.
        UIApplication.shared.isIdleTimerDisabled = false
        enter(.title)
    }

    /// Turns the camera on. False (and the "camera access needed" screen) when permission is
    /// refused, so nobody starts a game on a picture that will never arrive. A camera that can't
    /// be opened for another reason shows up as no frames arriving (see `expectFrames`).
    @discardableResult
    private func startCamera() -> Bool {
        let permission = AVCaptureDevice.authorizationStatus(for: .video)
        guard permission == .authorized || permission == .notDetermined else {
            enter(.needsCamera)
            return false
        }
        UIApplication.shared.isIdleTimerDisabled = true
        guard camera.start(settings.camera, mirror: settings.mirrorView, rotation: settings.cameraRotation) else {
            enter(.needsCamera)
            return false
        }
        cameraStarted = true
        expectFrames()
        return true
    }

    /// After the camera is (re)started, frames should follow within a few seconds. If none do,
    /// the camera couldn't be opened: say so instead of leaving everyone looking at a frozen
    /// picture or an empty "Who's playing?" screen.
    private func expectFrames() {
        let stamp = lastFrameAt
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
            guard let self, self.cameraStarted, self.phase != .title, self.phase != .needsCamera,
                  self.lastFrameAt <= stamp else { return }
            Diagnostics.log("Camera started but no frames arrived")
            self.enter(.needsCamera)
        }
    }

    /// The camera was taken away (a call, another app) or given back. Losing it mid-round pauses
    /// the game with a note; the camera restarts its own session when the interruption ends, and
    /// the players resume when ready.
    private func cameraInterruption(ended: Bool) {
        if ended {
            guard cameraStarted else { return }
            showToast("Camera is back!")
            expectFrames()
        } else if cameraStarted {
            if phase.inRound { pause(by: "a camera interruption") }
            showToast("Camera interrupted — paused.")
        }
    }

    /// The camera session hit an error it couldn't fix itself: pause the round and start it again.
    private func cameraRuntimeError() {
        guard cameraStarted else { return }
        if phase.inRound { pause(by: "a camera problem") }
        showToast("Camera problem — paused.")
        camera.start(settings.camera, mirror: settings.mirrorView, rotation: settings.cameraRotation)
        expectFrames()
    }

    /// A camera frame arrived (on the main queue) with the time it was taken. Bodies are found
    /// off the main thread; while that runs, newer frames are dropped, not queued, so the game
    /// never tracks where people were a moment ago.
    private func frameArrived(_ image: CGImage, capturedAt: Double) {
        guard !poseBusy, CACurrentMediaTime() - capturedAt <= 0.35 else { return }
        poseBusy = true
        frameCount += 1
        let wantLight = frameCount % 15 == 0
        poseQueue.async { [weak self] in
            guard let self else { return }
            let poses = Self.detectPoses(image, request: self.poseRequest)
            let light = wantLight ? Self.lightLevel(image) : nil
            DispatchQueue.main.async {
                self.poseBusy = false
                self.ingest(image, poses, light, capturedAt: capturedAt)
            }
        }
    }

    /// The bodies in one frame, biggest first (at most 6), in the frame's own coordinates.
    private static func detectPoses(_ image: CGImage, request: VNDetectHumanBodyPoseRequest) -> [Pose] {
        let handler = VNImageRequestHandler(cgImage: image, orientation: .up, options: [:])
        do {
            try handler.perform([request])
        } catch {
            return []
        }
        var poses = (request.results ?? []).compactMap { Pose(observation: $0) }
        poses.sort { $0.height > $1.height }
        return Array(poses.prefix(6))
    }

    /// Rough average brightness (0...1) of a frame, from a tiny copy of it. Only asked for every
    /// 15 frames, for the "too dark" hint.
    private static func lightLevel(_ image: CGImage) -> Double {
        let w = 48, h = 27
        var pixels = [UInt8](repeating: 0, count: w * h * 4)
        guard let ctx = CGContext(data: &pixels, width: w, height: h, bitsPerComponent: 8,
                                  bytesPerRow: w * 4, space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return 1 }
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        var total = 0.0
        for i in stride(from: 0, to: pixels.count, by: 4) {
            total += 0.299 * Double(pixels[i]) + 0.587 * Double(pixels[i + 1]) + 0.114 * Double(pixels[i + 2])
        }
        return total / Double(w * h) / 255.0
    }

    // MARK: - Frames

    private func ingest(_ image: CGImage, _ poses: [Pose], _ light: Double?, capturedAt: Double) {
        // A frame that took too long to get here shows where people were, not where they are:
        // tracking or judging it would score the past. The watchdog notices if this keeps happening.
        guard CACurrentMediaTime() - capturedAt <= 0.35 else { return }
        lastFrameAt = capturedAt
        if phase == .snapshot || phase == .reveal {
            // Keep the frozen frame on screen; still track people.
        }
        liveFrame = image
        if let light { lightLevel = light }
        // Bodies are stamped with when the picture was taken, so "last seen" means seen, not delivered.
        let now = capturedAt
        // Only "Who's playing?" takes new people (up to 8 at once, so onlookers can't use up the 4 places
        // before the players are found). After that the players are locked.
        let identifying = phase == .identify
        tracker.update(poses: poses, now: now, allowNew: identifying, maxTracks: identifying ? 8 : 4)
    }

    private func syncPlayers(now: Double) {
        var list = players
        if phase == .identify {
            tracker.prune(maxMissed: 45)  // about 1.5 s of frames
            let ids = Set(tracker.tracks.keys)
            // Someone left: a face check still running for them must not land on whoever takes
            // their slot number next.
            if list.contains(where: { !ids.contains($0.id) }) { invalidateFaceWork() }
            list.removeAll { !ids.contains($0.id) }
            // A slot number can be reused by a different person, so forget face data for slots that left.
            for id in Set(setupPrints.keys).subtracting(ids) { setupPrints[id] = nil }
            for id in Set(scanCounts.keys).subtracting(ids) { scanCounts[id] = nil }
            manualProfiles.formIntersection(ids)
            for id in ids.sorted() where !list.contains(where: { $0.id == id }) {
                list.append(Player(id: id))
            }
            list.sort { $0.id < $1.id }
        }
        for i in list.indices {
            if let tr = tracker.tracks[list[i].id] {
                let fresh = now - tr.lastSeen < Tracker.poseFreshness
                list[i].pose = fresh ? tr.pose : nil
                list[i].lastSeen = tr.lastSeen
                list[i].isAway = now - tr.lastSeen > 10
            } else {
                list[i].pose = nil
            }
        }
        players = list
    }

    /// Throws away any judging still running: its result belongs to a round that is over.
    private func invalidateJudging() {
        judgingGeneration += 1
        judging = false
        pendingJudging = nil
    }

    /// Throws away face checks still running for "Who's playing?", and frees their busy flags so the
    /// next check can start straight away (the thrown-away one won't clear them when it lands).
    private func invalidateFaceWork() {
        faceGeneration += 1
        faceBusy = false
        photoBusy = false
    }

    // MARK: - Main loop

    private func tick() {
        let now = CACurrentMediaTime()
        clock = now
        #if DEBUG
        // Screenshot demo: hold the round part way through its live part, so a picture taken any time later
        // shows the game being played (the simulator's launch times vary too much to time a picture).
        if ScreenshotDemo.freeze > 0, phase == .live, now - phaseStart > ScreenshotDemo.freeze * phaseDuration {
            phaseStart = now - ScreenshotDemo.freeze * phaseDuration
        }
        // The intro scene leaves the get-ready card up.
        if ScreenshotDemo.scene == "intro", phase == .modeIntro, now - phaseStart > 2 { phaseStart = now - 2 }
        // Hold the SNAP! moment a set time after the snap, or the points screen with all its lines in.
        if ScreenshotDemo.hold == "snap", phase == .snapshot || phase == .reveal {
            snapAt = now - ScreenshotDemo.snapAt
            if phase == .reveal, now - phaseStart > 0.5 { phaseStart = now - 0.5 }
        }
        if ScreenshotDemo.hold == "scoreboard", phase == .scoreboard, now - phaseStart > 2.5 { phaseStart = now - 2.5 }
        #endif
        syncPlayers(now: now)
        // Before the pause check: players who walked off during a pause must be found again to resume.
        if playersLocked { refind(now) }

        if isPaused {
            if anyFired(.handsUp, hold: 1.0) { resume() }
            return
        }
        // No camera picture for over a second mid-round: pause with a note instead of letting the
        // round run on blind and judging a picture from before it went missing.
        if (phase == .telegraph || phase == .live), lastFrameAt > 0, now - lastFrameAt > 1, now > frameGraceUntil {
            pause(by: "a lost camera picture")
            showToast("Lost the camera picture — paused.")
            return
        }
        // Body controls belong to the main player only, and only between rounds, so nobody pauses or
        // skips by accident while dodging. The phone's Pause button works any time.
        let betweenRounds = [Phase.reveal, .scoreboard, .modeIntro].contains(phase)
        // Too hot to keep going: hold between rounds (never mid-round) until the phone cools down.
        if betweenRounds && heat >= 2 {
            pause(by: "a hot phone. Let it cool down for a minute")
            return
        }
        if betweenRounds, let host = mainPlayer {
            if fired(.armsCrossed, host, hold: Self.pauseHold) {
                pause(by: host.name)
                return
            }
            if fired(.tPose, host, hold: 1.0) {
                skip()
                return
            }
        }
        let midRound = phase == .telegraph || phase == .live
        if [Phase.setup, .modeIntro, .telegraph, .live, .scoreboard, .results].contains(phase), now - lastIdentityScan > 1.2 * heatFactor,
           !(midRound && Self.scoresAsItGoes.contains(mode.kind)) {
            identityScan(now)
        }

        switch phase {
        case .needsCamera:
            banner = "Camera access needed"
        case .title:
            break
        case .identify:
            updateIdentify(now)
        case .setup:
            updateSetup(now)
        case .modeIntro:
            // The how-to-play screen starts the game by itself. "Raise both hands when ready" is gone: it didn't
            // speed anything up in play (Kelvin, 2026-12-11). P1's T-pose still skips it.
            if elapsed >= phaseDuration { startRound() }
        case .telegraph:
            mode.tick(phase: .telegraph, elapsed: elapsed, players: activePlayers)
            items = mode.items(phase: .telegraph, progress: progress)
            followFreeze()
            if elapsed >= phaseDuration {
                enter(.live)
                banner = mode.banner(phase: .live)
                // Statue Tag's players are dancing already: its watchers and sounds say when to freeze.
                if settings.announcer && mode.kind != .statueTag { SoundFX.shared.say("Go!") }
            }
        case .live:
            mode.tick(phase: .live, elapsed: elapsed, players: activePlayers)
            items = mode.items(phase: .live, progress: progress)
            // Some games change their call mid-round ("SWAP!", "DUCK!").
            let call = mode.banner(phase: .live)
            if call != banner { banner = call }
            followFreeze()
            // Each new "o" of "Joooom" plays a note, one step higher, and each "h" of Boss Battle's "Ohhhhh" an
            // electric buzz (Rhythm Dodge keeps its own beat).
            if let j = jomStretch {
                let step = min(Self.jomSteps, Int(j * Double(Self.jomSteps)))
                if step != lastJomStep {
                    lastJomStep = step
                    if mode.kind.thunderSnap { SoundFX.shared.charge(step) }
                    else if mode.kind != .rhythmDodge { SoundFX.shared.jom(step) }
                }
            }
            if elapsed >= phaseDuration { takeSnapshot() }
        case .snapshot:
            // Judging is taking too long: score the captured poses without outlines rather than
            // holding everyone on the frozen picture. The slow pass is dropped when it lands.
            if elapsed > 3, judging, let pending = pendingJudging {
                finishJudging(outlines: [:], poses: pending.poses, context: pending)
            }
        case .reveal:
            if elapsed >= phaseDuration { showScoreboard() }
        case .scoreboard:
            if elapsed >= phaseDuration { nextRound() }
        case .results:
            updateResults(now)
        }
    }

    private func enter(_ p: Phase) {
        Diagnostics.log("Game: \(p)" + (p.inRound ? ", \(mode.kind.title) round \(round + 1)" : ""))
        phase = p
        let fast = p == .telegraph || p == .live
        if fast != fastShutter {
            fastShutter = fast
            camera.setFastShutter(fast)
        }
        phaseStart = CACurrentMediaTime()
        clock = phaseStart
        lastJomStep = -1
        if p == .results || p == .setup || p == .identify {
            resetPointer()
            pointerNeedsRelease = true
        }
        updateMusic()
        // A TV/tabletop switch asked for mid-round lands now that the round is over.
        if let pending = pendingTabletop, [.scoreboard, .setup, .identify, .results, .title].contains(p) {
            applyTabletop(pending)
        }
    }

    // MARK: - Music

    /// Each game's background track. Rhythm Dodge has none during play: its beat is the music.
    private static func gameTrack(_ kind: ModeKind) -> Music.Track? {
        switch kind {
        case .boxDodge, .holeInWall, .hotPotato, .mirrorMe, .rocketPump: return .factory
        case .paintSplat, .teamShape, .funnyFaces, .statueTag, .popUpPals: return .house
        case .laserGrid, .rubberBand, .superSave: return .awake
        case .bossBattle: return .boss
        case .rhythmDodge: return nil
        }
    }

    /// Picks the music for the current screen: title, staging (also the get-ready screen), the game's own track
    /// through its rounds (quieter for the snapshot and the reveal), and a fanfare into the results tune.
    private func updateMusic() {
        var track: Music.Track?
        var intro: Music.Track?
        var level: Float = 1
        var held = false
        switch phase {
        case .needsCamera, .title:
            track = .title
        case .identify, .setup, .modeIntro:
            track = .lobby
        case .results:
            track = .results
            intro = .fanfare
        case .telegraph, .live, .snapshot, .reveal, .scoreboard:
            track = Self.gameTrack(mode.kind)
            if phase == .snapshot || phase == .reveal { level = 0.35 }
            // Statue Tag is musical statues: the music stops while a watcher looks, and at the snapshot.
            if mode.kind == .statueTag {
                held = phase == .snapshot || ((phase == .telegraph || phase == .live) && mode.freezing == true)
            }
        }
        if isPaused { level = 0.2 }
        Music.shared.cue(track, intro: intro, level: level, held: held)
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

    // MARK: - Who's playing? (identification)
    //
    // Kelvin (2026-12-11): players are identified on a screen of their own, before the game picker. Only saved
    // players can play: someone the game doesn't recognize is never added, and new players are made on the
    // phone first (Players, New player). Leaving this screen locks the players. From then on nobody new joins,
    // known or not, until "Change players" comes back here, and a locked player who goes missing is found
    // again only by face recognition (see `refind`).

    /// Up to 4 saved players found here, highest priority first: the players that get locked. Their slots
    /// (and so their colors) follow this order.
    var identifyTeam: [Player] {
        let found = players.filter { $0.profileID != nil }
        return Array(found.sorted { a, b in rank(a) != rank(b) ? rank(a) > rank(b) : a.id < b.id }.prefix(4))
    }

    /// Where a person in frame stands on "Who's playing?".
    enum Seat { case found, extra, checking, unknown }

    /// found: a saved player who will play. extra: a saved player found when 4 already are. checking: no clear
    /// look at their face yet. unknown: not a saved player (or set to "Not playing" on the phone).
    func seat(_ p: Player) -> Seat {
        if p.profileID != nil { return identifyTeam.contains { $0.id == p.id } ? .found : .extra }
        if manualProfiles.contains(p.id) || (setupPrints[p.id]?.count ?? 0) >= 3 { return .unknown }
        return .checking
    }

    /// "Who's playing?": keeps matching faces to saved players, shows hints, and runs the hand pointer over
    /// "Let's play!", which locks the players.
    private func updateIdentify(_ now: Double) {
        setBanner("Who's playing?")
        let store = ProfileStore.shared
        // Fast scans (every 0.35 s) only while someone's face data is still improving. Someone who stands far
        // back or looks away would otherwise keep the fast scan (and FaceNet) running all along.
        let learning = !store.profiles.isEmpty && players.contains {
            !scanSettled($0.id) && !manualProfiles.contains($0.id) && (setupPrints[$0.id]?.count ?? 0) < 3
        }
        if now - lastFaceScan > (learning ? 0.35 : 2.0) * heatFactor { scanFaces(now) }
        // Sharp stills give bigger faces than the video, so people standing far back are recognized too:
        // every 3 s for the first few, then every 8 s, while someone in frame isn't recognized.
        let unmatched = players.contains { $0.profileID == nil && !manualProfiles.contains($0.id) }
        if !photoBusy && unmatched && !store.profiles.isEmpty && now - lastPhotoAt > (photoCount < 5 ? 3.0 : 8.0) {
            takePortraitPhoto(now)
        }
        if now - lastCloseCheck > 1.0 { checkTooClose(now) }

        // A found player already wears the color their slot will have once the players are locked.
        let team = identifyTeam
        for i in players.indices {
            let slot = team.firstIndex { $0.id == players[i].id }
            if players[i].colorSlot != slot { players[i].colorSlot = slot }
        }

        // Hints, most important first.
        let seats = players.map { seat($0) }
        let newHint: String
        if lightLevel < 0.14 {
            newHint = "It's too dark. Turn on a light, and face a window rather than standing against one."
        } else if store.profiles.isEmpty {
            newHint = "No saved players yet. Add everyone who wants to play on the phone first: Players, New player."
        } else if faceTooClose {
            newHint = "Too close! Lean back until I can see your shoulders and arms. Then I can tell who you are."
        } else if players.isEmpty {
            newHint = settings.tabletop
                ? "Sit or stand about 1 to 1.5 m from the phone, and look at the camera."
                : "Step into the frame, 2.5 to 3 m (8 to 10 ft) from the phone, and look at the camera."
        } else if team.isEmpty {
            newHint = seats.contains(.checking)
                ? "Look at the camera so I can see who you are."
                : "I don't know anyone here. Only saved players can play: add players on the phone first."
        } else {
            // Kept short: upright, the hint card only fits about two lines of 50 letters.
            let who = mainPlayer.map { "\($0.name): " } ?? ""
            let lead = who + "hold your hand on Let's play! for \(pickHoldText)."
            let extras = players.filter { seat($0) == .extra }.map(\.name)
            if !extras.isEmpty {
                newHint = "Only 4 can play: \(Self.joined(extras)) \(extras.count == 1 ? "sits" : "sit") out. " + lead
            } else if seats.contains(.unknown) {
                newHint = "Not a player yet? Add yourself on the phone first. " + lead
            } else if seats.contains(.checking) {
                newHint = "Everyone, look at the camera. " + lead
            } else {
                newHint = "Everyone here? " + lead
            }
        }
        setHint(newHint)

        // The main player's hand on "Let's play!" locks the players.
        guard let c = updatePointer(now) else { return }
        let onGo = !team.isEmpty && IdentifyLayout.goRect(portrait: portraitLayout).contains(c)
        if hoverPicked(tile: onGo ? 0 : nil, arrow: nil, now: now) { lockPlayers() }
    }

    /// "Mei", "Mei and Ben", "Mei, Ben and Leo".
    static func joined(_ names: [String]) -> String {
        guard names.count > 1 else { return names.first ?? "" }
        return names.dropLast().joined(separator: ", ") + " and " + names[names.count - 1]
    }

    /// Ends "Who's playing?": the saved players found here (up to 4, by priority) become the players for the
    /// game picker and every game after it. Nobody else joins until "Change players".
    func lockPlayers() {
        guard phase == .identify else { return }
        let now = CACurrentMediaTime()
        let team = identifyTeam.filter { now - $0.lastSeen < 2 }
        guard !team.isEmpty else {
            showToast(ProfileStore.shared.profiles.isEmpty ? "Add players on the phone first!" : "Nobody found yet!")
            return
        }
        // Slots 0 to 3 in priority order, the same colors they wore while being found.
        var map: [Int: Int] = [:]
        var list: [Player] = []
        for (slot, p) in team.enumerated() {
            map[p.id] = slot
            var q = p
            q.id = slot
            q.colorSlot = nil
            q.isReady = true
            list.append(q)
        }
        tracker.renumber(map)
        var prints: [Int: [[Float]]] = [:]
        for (old, new) in map { prints[new] = setupPrints[old] }
        setupPrints = prints
        // Kept (renumbered) so a pick made by hand survives a trip back with "Change players".
        manualProfiles = Set(manualProfiles.compactMap { map[$0] })
        scanCounts = [:]
        holds = [:]
        faceTooClose = false
        refindLooks = [:]
        lockCount += 1
        invalidateFaceWork()
        players = list
        Diagnostics.log("Players locked: \(list.count)")
        SoundFX.shared.chime()
        if settings.announcer { SoundFX.shared.say("Let's play!") }
        openMenu()
    }

    /// The players are locked everywhere after "Who's playing?" (the game picker, the games, the results).
    var playersLocked: Bool { ![Phase.needsCamera, .title, .identify].contains(phase) }

    /// Back to "Who's playing?" from the game picker or the results, to add or swap players. Everyone still
    /// in frame stays found; anyone new has to be recognized as a saved player again.
    func changePlayers() {
        guard playersLocked else { return }
        isPaused = false
        items = []
        snapshot = nil
        showingStages = false
        menuPage = 0
        scanCounts = [:]
        lastPhotoAt = 0
        refindLooks = [:]
        lockCount += 1
        invalidateJudging()
        invalidateFaceWork()
        enter(.identify)
    }

    // MARK: - The game picker (players locked)

    /// The game picker over the live camera: hints, and the main player's hand over the game tiles.
    private func updateSetup(_ now: Double) {
        setBanner("Jom Snap!")
        let missing = players.filter { now - $0.lastSeen > 2 }.map(\.name)
        // Shorter next to the "Can't see" part, so the hint still fits.
        let who = mainPlayer.map { "\($0.name): " } ?? ""
        let pick = missing.isEmpty
            ? who + "put your hand on a game and hold it there for \(pickHoldText)."
            : who + "hold your hand on a game for \(pickHoldText)."
        let newHint: String
        if lightLevel < 0.14 {
            newHint = "It's too dark. Turn on a light, and face a window rather than standing against one."
        } else if !missing.isEmpty {
            newHint = "Can't see \(Self.joined(missing)): look at the camera to come back in. " + pick
        } else if !settings.upperBodyOnly && players.contains(where: { $0.pose != nil && !($0.pose?.hasFeet ?? false) }) {
            newHint = "Step back until your whole body, feet included, fits on screen."
        } else {
            newHint = pick
        }
        setHint(newHint)
        updateMenu(now)
    }

    /// Published values only change when they really differ, so SwiftUI doesn't redraw on every tick.
    private func setBanner(_ b: String) { if banner != b { banner = b } }
    private func setHint(_ h: String) { if hint != h { hint = h } }

    /// Faces only, no pictures: on "Who's playing?" a face is only used to find the saved player it belongs
    /// to. Players show their profile picture, and nobody else ever needs one.
    private var noPictures: [Int: Float] {
        Dictionary(uniqueKeysWithValues: players.map { ($0.id, Float.infinity) })
    }

    private func scanFaces(_ now: Double) {
        guard !faceBusy, let image = liveFrame else { return }
        var poses: [Int: Pose] = [:]
        for p in players { if let pose = p.pose { poses[p.id] = pose } }
        guard !poses.isEmpty else { return }
        lastFaceScan = now
        faceBusy = true
        let beat = noPictures
        let generation = faceGeneration
        faceQueue.async {
            let finds = VisionJobs.captureFaces(image: image, poses: poses, beat: beat)
            DispatchQueue.main.async {
                // The people changed while this ran: its finds belong to old slot numbers.
                guard generation == self.faceGeneration else { return }
                self.faceBusy = false
                let printsBefore = self.setupPrints.mapValues(\.count)
                self.apply(finds)
                for id in poses.keys {
                    let improved = min(3, self.setupPrints[id]?.count ?? 0) > min(3, printsBefore[id] ?? 0)
                    var c = self.scanCounts[id] ?? (total: 0, stale: 0)
                    c.total += 1
                    c.stale = improved ? 0 : c.stale + 1
                    self.scanCounts[id] = c
                }
            }
        }
    }

    /// Per person on "Who's playing?": face scans so far, and scans since their face data last improved.
    /// Settled people drop to the slow scan.
    private var scanCounts: [Int: (total: Int, stale: Int)] = [:]

    private func scanSettled(_ id: Int) -> Bool {
        guard let c = scanCounts[id] else { return false }
        return c.stale >= 3 || c.total >= 10
    }

    /// Faces are only matched to tracked bodies. Someone very close shows a big face but too little body
    /// for the body tracker, so they never become a player and their face is never matched (Kelvin hit this
    /// on 1.8.0). Spot a big face with no tracked body under it and tell them to lean back.
    private func checkTooClose(_ now: Double) {
        guard identifyTeam.count < 4 else {
            faceTooClose = false
            return
        }
        guard !closeBusy, let image = liveFrame else { return }
        lastCloseCheck = now
        closeBusy = true
        let heads = players.compactMap { $0.pose?.head }
        faceQueue.async {
            var close = false
            for face in VisionJobs.bigFaces(image: image, minSize: 0.18) {
                let zone = face.insetBy(dx: -face.width * 0.5, dy: -face.height * 0.5)
                // A face on a tracked body is already being checked, so that person is fine.
                if !heads.contains(where: { zone.contains($0) }) { close = true }
            }
            DispatchQueue.main.async {
                self.closeBusy = false
                if self.faceTooClose != close { self.faceTooClose = close }
            }
        }
    }

    // MARK: - Sharp faces from a full-resolution still

    private var photoBusy = false
    private var photoCount = 0
    private var lastPhotoAt: Double = 0

    /// The video is a centered crop of the photo: each pose in photo coordinates.
    private static func photoPoses(_ poses: [Int: Pose], videoAspect va: CGFloat, photo: CGImage) -> [Int: Pose] {
        let pa = CGFloat(photo.width) / CGFloat(max(1, photo.height))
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
        return mapped
    }

    private func takePortraitPhoto(_ now: Double) {
        var poses: [Int: Pose] = [:]
        for p in players { if let pose = p.pose { poses[p.id] = pose } }
        guard !poses.isEmpty else { return }
        photoBusy = true
        photoCount += 1
        lastPhotoAt = now
        let va = frameAspect
        let beat = noPictures
        let generation = faceGeneration
        camera.capturePhoto { [weak self] image in
            guard let self else { return }
            guard let image else {
                DispatchQueue.main.async { if generation == self.faceGeneration { self.photoBusy = false } }
                return
            }
            let mapped = Self.photoPoses(poses, videoAspect: va, photo: image)
            self.faceQueue.async {
                let finds = VisionJobs.captureFaces(image: image, poses: mapped, beat: beat)
                DispatchQueue.main.async {
                    // The people changed while the still was taken: don't match its faces to
                    // whoever holds those slot numbers now.
                    guard generation == self.faceGeneration else { return }
                    self.photoBusy = false
                    self.apply(finds)
                }
            }
        }
    }

    // MARK: - Main player and priority

    /// Higher wins the main player spot: saved profiles by their order on the Profiles screen.
    private func rank(_ p: Player) -> Int {
        let store = ProfileStore.shared
        guard let i = store.priority(of: p.profileID) else { return 0 }  // not a saved player
        return store.profiles.count - i
    }

    /// The player who runs the game with body gestures (menus, skip, pause, continue): the highest-priority
    /// saved player in frame, lowest slot on a tie. Anyone (a kid included) gets it when nobody higher is
    /// playing. Someone the game doesn't recognize never does.
    var mainPlayer: Player? {
        let known = activePlayers.filter { $0.profileID != nil }
        let pool = known.filter { $0.pose != nil }
        let list = pool.isEmpty ? known : pool
        return list.min { a, b in rank(a) != rank(b) ? rank(a) > rank(b) : a.id < b.id }
    }

    // MARK: - Keeping the right person on the right score
    //
    // The game follows bodies, and body tracking can swap two people who cross paths. Without a check,
    // the next snapshot gives one player's points to the other. So at each snapshot (and quietly between
    // rounds) the face model checks who is who and swaps the tracks back. Nothing is shown on screen:
    // the profile picture simply stays above the right person.

    private var lastIdentityScan: Double = 0
    /// Exposure capped for sharp, fast-moving joints (telegraph and live only).
    private var fastShutter = false

    // MARK: Heat guard

    /// 0 = fine, 1 = warm (ease off: fewer effects, slower face scans, camera at 24 fps), 2 = hot (also hold
    /// the game between rounds until it cools). The highest of the phone's thermal state and the camera's.
    @Published private(set) var heat = 0
    private var cameraPressure = 0

    private func updateHeat() {
        let thermal: Int
        switch ProcessInfo.processInfo.thermalState {
        case .critical: thermal = 2
        case .serious: thermal = 1
        default: thermal = 0
        }
        let level = max(thermal, cameraPressure)
        guard level != heat else { return }
        let wasCool = heat == 0
        heat = level
        Diagnostics.log("Heat guard level \(level) (phone \(ProcessInfo.processInfo.thermalState.name), camera \(cameraPressure))")
        camera.setCoolDown(level > 0)
        if level > 0 && wasCool { showToast("Your phone is warm, so the game is easing off a little.") }
    }

    /// Slower face scans while the phone is warm.
    private var heatFactor: Double { heat > 0 ? 2 : 1 }
    /// Games that add points or keep per-player reference poses during the round, keyed by player slot. A
    /// mid-round swap would mix those up (Statue Tag would call both players "Wobbly!"), so these games only
    /// fix swaps between rounds. Stopgap until the modes can swap their own per-player state.
    private static let scoresAsItGoes: Set<ModeKind> = [.paintSplat, .rhythmDodge, .bossBattle, .rubberBand, .statueTag,
                                                         .hotPotato, .mirrorMe, .superSave, .popUpPals, .rocketPump]
    private var identityBusy = false

    /// Each playing person's face references: their profile's signatures plus faces seen this session.
    private func identityRefs() -> [Int: [[Float]]] {
        var refs: [Int: [[Float]]] = [:]
        for p in activePlayers {
            var list = setupPrints[p.id] ?? []
            if let prof = ProfileStore.shared.profile(p.profileID) { list += prof.signatures }
            if !list.isEmpty { refs[p.id] = list }
        }
        return refs
    }

    /// Between rounds: if two tracks have swapped people, swap them back.
    private func identityScan(_ now: Double) {
        lastIdentityScan = now
        guard !identityBusy, let image = liveFrame, FaceRecognizer.shared.isAvailable else { return }
        let refs = identityRefs()
        guard refs.count >= 2 else { return }
        var poses: [Int: Pose] = [:]
        for p in activePlayers { if let pose = p.pose { poses[p.id] = pose } }
        guard poses.count >= 2 else { return }
        identityBusy = true
        let lock = lockCount
        faceQueue.async {
            let faces = VisionJobs.faceSignatures(image: image, poses: poses)
            let swaps = IdentityCheck.swaps(faces: faces, refs: refs)
            DispatchQueue.main.async {
                self.identityBusy = false
                // Players were locked or unlocked while this ran: slot numbers may mean other
                // people now, so swapping tracks would mix up the wrong scores.
                guard lock == self.lockCount else { return }
                for (a, b) in swaps { self.tracker.swap(a, b) }
            }
        }
    }

    // MARK: - Profiles and face recognition
    //
    // Faces are matched to the profiles created ahead of time on "Who's playing?". After that each player's
    // profile is locked and the game follows bodies, with faces only used quietly: to undo swaps (above) and
    // to find a missing player again (`refind`).

    /// Face signatures collected for each person on "Who's playing?" (newest last). Also each player's own
    /// face reference for the snapshot checks and for finding them again.
    private var setupPrints: [Int: [[Float]]] = [:]
    /// Players whose profile the host picked by hand on the phone; never changed automatically.
    @Published private(set) var manualProfiles: Set<Int> = []
    private var greeted: Set<UUID> = []

    /// Collects the faces found on "Who's playing?" and matches them to saved players.
    private func apply(_ finds: [VisionJobs.FaceFind]) {
        guard phase == .identify else { return }
        for f in finds {
            guard players.contains(where: { $0.id == f.playerID }), let sig = f.signature else { continue }
            var list = setupPrints[f.playerID] ?? []
            list.append(sig)
            setupPrints[f.playerID] = Array(list.suffix(8))
        }
        matchProfiles()
    }

    /// Pairs the people in frame with saved profiles: the closest pairs overall win, each profile used once.
    /// Needs a few prints per person (votes) before it commits, then settles so it stops flickering.
    private func matchProfiles() {
        let store = ProfileStore.shared
        guard !store.profiles.isEmpty else { return }
        // Matching keeps running on the staging screen, so a wrong early guess fixes itself.
        let fixed = manualProfiles
        let taken = Set(players.filter { fixed.contains($0.id) }.compactMap(\.profileID))
        let open = players.filter { !fixed.contains($0.id) && (setupPrints[$0.id]?.count ?? 0) >= 3 }
        guard !open.isEmpty else { return }

        var pairs: [(score: Float, player: Int, profile: Profile)] = []
        for p in open {
            let sigs = setupPrints[p.id] ?? []
            for prof in store.profiles where !taken.contains(prof.id) {
                if let sim = store.similarity(sigs, to: prof), sim >= ProfileStore.matchThreshold { pairs.append((sim, p.id, prof)) }
            }
        }
        pairs.sort { $0.score > $1.score }
        var usedPlayers = Set<Int>(), usedProfiles = taken
        var result: [Int: Profile] = [:]
        for pair in pairs where !usedPlayers.contains(pair.player) && !usedProfiles.contains(pair.profile.id) {
            usedPlayers.insert(pair.player)
            usedProfiles.insert(pair.profile.id)
            result[pair.player] = pair.profile
        }
        for p in open {
            guard let i = players.firstIndex(where: { $0.id == p.id }) else { continue }
            if let prof = result[p.id] {
                if players[i].profileID != prof.id { assign(prof, to: i) }
            } else if players[i].profileID != nil {
                clearProfile(i)
            }
        }
    }

    private func assign(_ profile: Profile, to i: Int) {
        players[i].profileID = profile.id
        players[i].profileName = profile.name
        if let img = ProfileStore.shared.image(for: profile) { players[i].avatar = img }
        players[i].avatarQuality = 100
        if !greeted.contains(profile.id) {
            greeted.insert(profile.id)
            showToast("Hi, \(profile.name)!")
            SoundFX.shared.good()
            if settings.announcer { SoundFX.shared.say("Hi, \(profile.name)!") }
        }
    }

    private func clearProfile(_ i: Int) {
        players[i].profileID = nil
        players[i].profileName = nil
        players[i].avatar = nil
        players[i].avatarQuality = -1
    }

    /// The host's "who is this?" pick on the phone, on "Who's playing?" only. Nil means "Not playing".
    func setProfile(_ profileID: UUID?, for playerID: Int) {
        guard phase == .identify, let i = players.firstIndex(where: { $0.id == playerID }) else { return }
        // Take the profile away from whoever had it.
        if let pid = profileID, let j = players.firstIndex(where: { $0.profileID == pid }), j != i {
            clearProfile(j)
            manualProfiles.remove(players[j].id)
        }
        manualProfiles.insert(playerID)
        if let pid = profileID, let prof = ProfileStore.shared.profiles.first(where: { $0.id == pid }) {
            greeted.insert(prof.id)
            assign(prof, to: i)
            // A confirmed match is a good face to learn from.
            if let last = setupPrints[playerID]?.last { ProfileStore.shared.learn(pid, signature: last) }
        } else {
            clearProfile(i)
        }
    }

    /// Profile creation: takes a full-resolution photo with the game camera and finds the face in it.
    func captureProfileShot(_ done: @escaping (VisionJobs.ProfileShot?, [Float]?) -> Void) {
        let frame = liveFrame
        camera.capturePhoto(largest: true) { [weak self] image in
            guard let self else { return }
            self.faceQueue.async {
                let shot = image.flatMap { VisionJobs.profileShot(image: $0) }
                // A second signature from the video frame helps recognition under game conditions.
                let extra = frame.flatMap { VisionJobs.profileShot(image: $0) }?.signature
                DispatchQueue.main.async { done(shot, extra) }
            }
        }
    }

    /// Updates names after a profile is renamed in settings. A locked player whose profile was deleted
    /// leaves the game: nobody plays without a saved profile.
    func refreshProfileNames() {
        let byID = Dictionary(uniqueKeysWithValues: ProfileStore.shared.profiles.map { ($0.id, $0) })
        for i in players.indices {
            guard let pid = players[i].profileID else { continue }
            if let p = byID[pid] {
                players[i].profileName = p.name
            } else {
                clearProfile(i)
            }
        }
        if playersLocked {
            players.removeAll { $0.profileID == nil }
            tracker.keepOnly(Set(players.map(\.id)))
        }
    }

    /// Just before a game starts: at least one of the locked players has to be in frame.
    private func someoneHere() -> Bool {
        guard !activePlayers.isEmpty else {
            showToast("Step into the frame first!")
            return false
        }
        SoundFX.shared.chime()
        return true
    }

    // MARK: - Finding a missing player again
    //
    // Kelvin (2026-12-11): "If a player is missing, use face recognition to find him/her." A locked player the
    // body tracker has lost for more than a second is never given a body by guessing (a stranger could be
    // standing there). Instead, faces on bodies nobody is following are compared with the missing players'
    // faces. One very sure look, or two good looks in a row at the same spot, puts the player back on that
    // body. Quiet, like the swap check: the profile picture just comes back over their head.

    private var refindBusy = false
    private var lastRefind: Double = 0
    private var lastRefindPhoto: Double = 0
    /// A good (not yet sure) look per missing player: where that body was, and when.
    private var refindLooks: [Int: (at: CGPoint, time: Double)] = [:]
    /// Goes up whenever the players are locked or unlocked, so a face check that started before can't put
    /// anyone back under an old slot number.
    private var lockCount = 0

    private func refind(_ now: Double) {
        guard !refindBusy, now - lastRefind > 0.6 * heatFactor, let image = liveFrame,
              FaceRecognizer.shared.isAvailable else { return }
        let missing = Set(players.filter { now - $0.lastSeen > Tracker.poseFreshness }.map(\.id))
        let bodies = tracker.unassigned
        guard !missing.isEmpty, !bodies.isEmpty else { return }
        // Every locked player's faces: a face that could be someone already playing must not count.
        var refs: [Int: [[Float]]] = [:]
        for p in players {
            var list = setupPrints[p.id] ?? []
            if let prof = ProfileStore.shared.profile(p.profileID) { list += prof.signatures }
            if !list.isEmpty { refs[p.id] = list }
        }
        guard missing.contains(where: { refs[$0] != nil }) else { return }
        var poses: [Int: Pose] = [:]
        for (i, b) in bodies.prefix(6).enumerated() { poses[i] = b }
        lastRefind = now
        refindBusy = true
        let lock = lockCount
        // A missing player standing far back may have a face too small in the video. Between rounds (never
        // while people are dodging), a full-size still every few seconds gives a bigger face.
        let longGone = players.contains { missing.contains($0.id) && now - $0.lastSeen > 2 }
        let calm = ![Phase.telegraph, .live, .snapshot].contains(phase)
        let useStill = longGone && calm && !photoBusy && now - lastRefindPhoto > 4 * heatFactor
        if useStill {
            lastRefindPhoto = now
            photoBusy = true
            let va = frameAspect
            camera.capturePhoto { [weak self] photo in
                guard let self else { return }
                guard let photo else {
                    DispatchQueue.main.async {
                        self.photoBusy = false
                        self.refindBusy = false
                    }
                    return
                }
                let mapped = Self.photoPoses(poses, videoAspect: va, photo: photo)
                self.faceQueue.async {
                    let faces = VisionJobs.faceSignatures(image: photo, poses: mapped)
                    let looks = RefindCheck.looks(faces: faces, refs: refs, missing: missing)
                    DispatchQueue.main.async {
                        self.photoBusy = false
                        self.refindBusy = false
                        if lock == self.lockCount { self.useLooks(looks, poses: poses) }
                    }
                }
            }
            return
        }
        faceQueue.async {
            let faces = VisionJobs.faceSignatures(image: image, poses: poses)
            let looks = RefindCheck.looks(faces: faces, refs: refs, missing: missing)
            DispatchQueue.main.async {
                self.refindBusy = false
                if lock == self.lockCount { self.useLooks(looks, poses: poses) }
            }
        }
    }

    /// Puts players back on the bodies their faces were seen on: straight away for a sure look, otherwise on
    /// the second good look in a row near the same spot.
    private func useLooks(_ looks: [Int: (player: Int, sim: Float)], poses: [Int: Pose]) {
        guard playersLocked else { return }
        let now = CACurrentMediaTime()
        for (body, look) in looks {
            guard let center = poses[body]?.center else { continue }
            var ok = look.sim >= RefindCheck.sure
            if !ok, let prev = refindLooks[look.player], now - prev.time < 3,
               hypot(prev.at.x - center.x, prev.at.y - center.y) < 0.15 {
                ok = true
            }
            if ok {
                refindLooks[look.player] = nil
                if tracker.attach(look.player, near: center, now: now) {
                    Diagnostics.log("Player \(look.player + 1) found again by face")
                }
            } else {
                refindLooks[look.player] = (at: center, time: now)
            }
        }
    }

    // MARK: - Game picker on the staging screen
    //
    // The main player's real hand is the pointer: wherever it is on screen is what it touches.
    // Holding it on a tile or an arrow for `pickHold` seconds (a setting, 3 to start with) picks it.

    @Published private(set) var menuCursor: CGPoint?
    @Published private(set) var menuHover: Int?
    /// -1 or 1 while the hand is on the left or right arrow.
    @Published private(set) var menuArrow: Int?
    /// Width / height of the screen players are looking at (the TV, or the phone in tabletop mode).
    /// Set by the game view; used to turn camera positions into screen positions for the hand pointer.
    @Published var viewAspect: CGFloat = 16.0 / 9.0
    /// Seconds the main player's hand has to stay on a choice to pick it (Settings: Hold to pick, typed in, so
    /// 1.5 or 1.8 work too: Kelvin, 2026-12-11).
    var pickHold: Double { GameSettings.holdRange.contains(settings.pointerHold) ? settings.pointerHold : 3 }
    /// "3 seconds" or "1.5 seconds", for hints.
    var pickHoldText: String {
        let text = GameSettings.secondsText(pickHold)
        return "\(text) second\(text == "1" ? "" : "s")"
    }
    @Published private(set) var menuHoverProgress: Double = 0
    @Published private(set) var menuOwner: Int?
    /// The hand pointer wears the main player's own color.
    var pointerColor: Color { players.first { $0.id == menuOwner }?.color ?? .white }
    /// Game picker, or a game's stage picker (every game has 10 stages, see Stages.swift).
    @Published private(set) var showingStages = false
    /// The game whose stages are showing.
    @Published private(set) var stagesFor: ModeKind = .boxDodge
    /// Which page of the game menu is showing (see MenuPages).
    @Published private(set) var menuPage = 0
    /// The game screen is taller than it is wide (tabletop mode held upright). Set by the game view.
    @Published var portraitLayout = false
    /// The stage being played (or last played). Party games use each game's first stage without stars.
    @Published private(set) var stage = GameStage(kind: .boxDodge, index: 0)
    private var menuHoverStart: Double = 0
    private var ownerActiveAt: Double = 0
    private var smoothCursor: CGPoint?
    /// Set when a screen with hand-picked tiles opens: the hand has to come off the tiles once before it can
    /// pick anything. "Let's play!" and the results screen's "Pick a game" sit where the middle game tile
    /// appears next, so a hand still held there would otherwise go on to pick that game.
    private var pointerNeedsRelease = false

    /// Back to the staging screen (game picker) with the players still in frame.
    func openMenu() {
        items = []
        snapshot = nil
        isPaused = false
        invalidateJudging()
        resetPointer()
        showingStages = false
        menuPage = 0
        banner = "Pick a game!"
        enter(.setup)
    }

    private func resetPointer() {
        menuOwner = nil
        menuCursor = nil
        menuHover = nil
        menuArrow = nil
        menuHoverProgress = 0
        smoothCursor = nil
    }

    func openStages(_ kind: ModeKind) {
        if phase != .setup { openMenu() }
        stagesFor = kind
        showingStages = true
        menuPage = 0
        menuHover = nil
        menuHoverProgress = 0
        menuHoverStart = clock
        // The stage tiles appear where the game tiles were: no picking a stage with the hand still there.
        pointerNeedsRelease = true
    }

    func closeStages() {
        showingStages = false
        menuPage = 0
        menuHover = nil
        menuHoverProgress = 0
        pointerNeedsRelease = true
    }

    func pick(stage: GameStage) {
        guard someoneHere() else { return }
        self.stage = stage
        startMatch(stage.kind)
    }

    /// The left and right arrows: other pages of games, or back out of the stage list.
    func turnPage(_ d: Int) {
        SoundFX.shared.good()
        // On the first page of stages, the left arrow goes back to the games.
        if showingStages && d < 0 && menuPage == 0 {
            closeStages()
            return
        }
        // On the first page of games, it goes back to "Who's playing?" to change the players.
        if !showingStages && d < 0 && menuPage == 0 {
            changePlayers()
            return
        }
        let n = MenuPages.pageCount(menuTotal, portrait: portraitLayout)
        menuPage = (menuPage + d + n) % n
        menuHover = nil
        menuHoverProgress = 0
    }

    /// Everything on the current list (games, or a game's stages), across all pages.
    var menuTotal: Int { showingStages ? GameStage.count : MenuPages.all.count }
    /// More than one page: the right arrow only shows (and works) then. A game's 10 stages fit on one
    /// landscape page.
    var menuHasPages: Bool { MenuPages.pageCount(menuTotal, portrait: portraitLayout) > 1 }
    /// What's on the current page, as indexes into that list.
    var menuRange: Range<Int> { MenuPages.range(menuPage, total: menuTotal, portrait: portraitLayout) }
    private var menuCount: Int { menuRange.count }

    private func pickTile(_ idx: Int) {
        SoundFX.shared.good()
        let i = menuRange.lowerBound + idx
        if showingStages {
            guard i < GameStage.count else { return }
            pick(stage: GameStage(kind: stagesFor, index: i))
            return
        }
        guard i < MenuPages.all.count else { return }
        choose(MenuPages.all[i])
    }

    /// Picks a menu tile (by gesture or tap).
    func choose(_ tile: MenuTile) {
        switch tile {
        case let .mode(kind): openStages(kind)
        case .party: if someoneHere() { startParty() }
        }
    }

    private func updateMenu(_ now: Double) {
        // T-pose on the stage screen goes back to the game list.
        if showingStages, let host = mainPlayer, fired(.tPose, host, hold: 1.0) {
            closeStages()
            return
        }
        guard let c = updatePointer(now) else { return }
        let portrait = portraitLayout
        let idx = MenuLayout.tileIndex(at: c, count: menuCount, portrait: portrait)
        var arrow: Int?
        if idx == nil {
            if MenuLayout.arrowRect(-1, portrait: portrait).contains(c) { arrow = -1 }
            else if menuHasPages && MenuLayout.arrowRect(1, portrait: portrait).contains(c) { arrow = 1 }
        }
        guard hoverPicked(tile: idx, arrow: arrow, now: now) else { return }
        if let idx { pickTile(idx) } else if let arrow { turnPage(arrow) }
    }

    /// Moves the pointer to the main player's hand: their right hand, or the left one if the right can't be seen.
    /// Nil when there's no main player or hand to follow.
    private func updatePointer(_ now: Double) -> CGPoint? {
        guard let host = mainPlayer, let pose = host.pose,
              let hand = Gestures.pointingHand(pose, mirrored: settings.mirrorView) else {
            if now - ownerActiveAt > 0.4 {
                resetPointer()
                // A lowered hand counts as taking it off the tiles.
                pointerNeedsRelease = false
            }
            return nil
        }
        ownerActiveAt = now
        if menuOwner != host.id { menuOwner = host.id }
        let target = screenPoint(hand)
        let prev = smoothCursor ?? target
        let c = CGPoint(x: prev.x + (target.x - prev.x) * 0.35, y: prev.y + (target.y - prev.y) * 0.35)
        smoothCursor = c
        menuCursor = c
        return c
    }

    /// Hover timing for the staging and results screens: true once the hand has stayed on the same tile or
    /// arrow for the hold time.
    private func hoverPicked(tile idx: Int?, arrow: Int?, now: Double) -> Bool {
        if pointerNeedsRelease {
            if idx == nil && arrow == nil { pointerNeedsRelease = false }
            if menuHover != nil { menuHover = nil }
            if menuArrow != nil { menuArrow = nil }
            if menuHoverProgress != 0 { menuHoverProgress = 0 }
            return false
        }
        if idx != menuHover || arrow != menuArrow {
            menuHover = idx
            menuArrow = arrow
            menuHoverStart = now
        }
        let onSomething = idx != nil || arrow != nil
        let progress = onSomething ? min(1, (now - menuHoverStart) / pickHold) : 0
        if progress != menuHoverProgress { menuHoverProgress = progress }
        guard progress >= 1 else { return false }
        menuHover = nil
        menuArrow = nil
        menuHoverProgress = 0
        menuHoverStart = now
        return true
    }

    // MARK: - What's next, on the results screen
    //
    // Like the staging screen: the camera is live, and the main player's hand picks from tiles along the top.

    enum ResultsChoice: Hashable { case nextStage, playAgain, pickGame, finish }

    /// The results screen's choices, left to right. Next stage after any game's stage with one to follow.
    var resultsChoices: [ResultsChoice] {
        var c: [ResultsChoice] = []
        if nextStage != nil { c.append(.nextStage) }
        c += [.playAgain, .pickGame, .finish]
        return c
    }

    private func updateResults(_ now: Double) {
        if let main = mainPlayer {
            setHint("\(main.name): put your hand on a choice and hold it there for \(pickHoldText).")
        } else {
            setHint("Put your hand on a choice and hold it there for \(pickHoldText).")
        }
        // A short wait first, so arms raised in celebration don't pick anything while the winner is announced.
        guard elapsed > 2.5 else { return }
        let choices = resultsChoices
        guard let c = updatePointer(now) else { return }
        let idx = ResultsLayout.tileIndex(at: c, count: choices.count, portrait: portraitLayout)
        guard hoverPicked(tile: idx, arrow: nil, now: now), let idx, idx < choices.count else { return }
        chooseAfterResults(choices[idx])
    }

    /// A results-screen choice, by hand or by tapping its tile on the phone.
    func chooseAfterResults(_ choice: ResultsChoice) {
        guard phase == .results else { return }
        SoundFX.shared.good()
        switch choice {
        case .nextStage: if let next = nextStage { pick(stage: next) }
        case .playAgain: startMatch()
        case .pickGame: openMenu()
        case .finish: goToTitle()
        }
    }

    /// A camera position (0...1) as a position on the screen players are watching (0...1).
    /// The camera picture fills the screen and its edges may be cropped, so this undoes that crop.
    func screenPoint(_ p: CGPoint) -> CGPoint {
        let a = max(0.2, frameAspect), v = max(0.2, viewAspect)
        let h = max(1, v / a)           // camera picture height, in screen heights
        let sx = h * a / v, sy = h      // camera picture size relative to the screen
        return CGPoint(x: (p.x - 0.5) * sx + 0.5, y: (p.y - 0.5) * sy + 0.5)
    }

    /// Start: a fresh "Who's playing?" with nobody found yet.
    func startIdentify() {
        faceTooClose = false
        scanCounts = [:]
        photoCount = 0
        lastPhotoAt = 0
        tracker.reset()
        players = []
        setupPrints = [:]
        manualProfiles = []
        greeted = []
        refindLooks = [:]
        snapshots = []
        snapshot = nil
        items = []
        isPaused = false
        holds = [:]
        showingStages = false
        menuPage = 0
        invalidateJudging()
        invalidateFaceWork()
        lockCount += 1
        enter(.identify)
    }

    // MARK: - Match flow

    private(set) var lastKind: ModeKind = .boxDodge

    // Party mode: 3 random games in one match with one running scoreboard.
    @Published private(set) var isParty = false
    @Published private(set) var partyQueue: [ModeKind] = []
    @Published private(set) var partyIndex = 0
    private var partyRoundsEach = 2
    private var lastWasParty = false

    var modeTitle: String {
        let base = stage.kind == mode.kind ? "\(mode.kind.title): \(stage.title)" : mode.kind.title
        return isParty ? "Party \(partyIndex + 1)/\(partyQueue.count) · \(base)" : base
    }

    func startParty() {
        let n = activePlayers.count
        let pool = ModeKind.allCases.filter { $0.minPlayers <= max(1, n) }
        partyQueue = Array(pool.shuffled().prefix(3))
        partyIndex = 0
        partyRoundsEach = max(2, settings.roundsPerMatch / 3)
        lastWasParty = true
        startMatch(partyQueue[0], party: true)
        totalRounds = partyRoundsEach * partyQueue.count
    }

    func startMatch(_ kind: ModeKind? = nil, party: Bool = false) {
        if kind == nil && lastWasParty && !party {
            startParty()
            return
        }
        isParty = party
        if !party { lastWasParty = false }
        if let kind { lastKind = kind }
        // Party games play each game's first stage without stars; a game started any other way without a
        // stage picked starts at its first one.
        if party { stage = GameStage(kind: lastKind, index: partyStage(lastKind)) }
        else if stage.kind != lastKind { stage = GameStage(kind: lastKind, index: 0) }
        for i in players.indices {
            players[i].score = 0
            players[i].lastDelta = 0
            players[i].cleanStreak = 0
        }
        snapshots = []
        snapshot = nil
        round = 0
        totalRounds = settings.roundsPerMatch
        invalidateJudging()
        matchStartedAt = CACurrentMediaTime()
        mode = lastKind.make()
        items = []
        banner = mode.kind.title
        enter(.modeIntro)
        if settings.announcer { SoundFX.shared.say("\(mode.kind.title)! Get ready!") }
    }

    /// The part of the camera picture actually on the screen players watch (the picture fills the
    /// screen and its edges may be cropped), in camera-picture units. The same crop `screenPoint`
    /// undoes: the picture stands `h` screen-heights tall, so this much of it shows.
    private var visibleRect: CGRect {
        let a = max(0.2, frameAspect), v = max(0.2, viewAspect)
        let h = max(1, v / a)
        let vw = min(1, v / (h * a)), vh = min(1, 1 / h)
        return CGRect(x: (1 - vw) / 2, y: (1 - vh) / 2, width: vw, height: vh)
    }

    private func startRound() {
        snapshot = nil
        musicFrozen = false
        frameGraceUntil = CACurrentMediaTime() + 1
        let inMode = isParty ? round % partyRoundsEach : round
        var ctx = RoundContext(round: inMode, roundsInMode: isParty ? partyRoundsEach : totalRounds, players: activePlayers,
                               settings: settings, level: stage.kind == mode.kind ? stage.index : 0, aspect: frameAspect)
        ctx.visibleRect = visibleRect
        mode.startRound(ctx)
        items = mode.items(phase: .telegraph, progress: 0)
        banner = mode.banner(phase: .telegraph)
        enter(.telegraph)
        SoundFX.shared.riser(duration: mode.telegraphDuration)
    }

    private func takeSnapshot() {
        // No fresh picture to judge: pause with a note rather than hanging in the live part or
        // scoring a picture from before the camera went missing.
        guard let image = liveFrame, CACurrentMediaTime() - lastFrameAt <= 1 else {
            pause(by: "a lost camera picture")
            showToast("Lost the camera picture — paused.")
            return
        }
        // Tell the game exactly when the shutter fell, counted from the round's start, before the
        // phase changes: games that move things on a schedule freeze them at this moment.
        let intoRound = (phase == .live ? mode.telegraphDuration : 0) + elapsed
        mode.setFreeze(at: min(max(0, intoRound), mode.telegraphDuration + mode.liveDuration))
        enter(.snapshot)
        // "SNAP!" now slams in along the bottom (JomSnapLayer), so only a game's own word ("BOOM!") goes on top.
        let call = mode.banner(phase: .frozen)
        banner = call == "SNAP!" ? "" : call
        // SNAP!: the shutter closes and opens on the photo (ShutterFlash), with its sound. Boss Battle's snap is
        // a lightning strike instead (StormFlash, LightningLayer).
        snapAt = CACurrentMediaTime()
        if mode.kind.thunderSnap { SoundFX.shared.thunder() } else { SoundFX.shared.shutter() }
        var poses: [Int: Pose] = [:]
        for p in activePlayers { if let pose = p.pose { poses[p.id] = pose } }
        items = mode.items(phase: .frozen, progress: 1)
        snapshot = Snapshot(image: image, items: items, poses: poses, results: [:], title: "")
        let needsOutlines = mode.needsOutlines
        let needsFaces = mode.needsFaces
        // Capture the round as it is now: judging runs behind the scenes, and the points must come
        // from this game, these players and these settings, whatever happens meanwhile.
        judgingGeneration += 1
        let context = JudgingContext(generation: judgingGeneration, mode: mode, settings: settings,
                                     players: activePlayers, poses: poses, image: image, round: round, title: modeTitle)
        pendingJudging = context
        let refs = FaceRecognizer.shared.isAvailable && poses.count >= 2 ? identityRefs() : [:]
        judging = true
        judgeQueue.async {
            // Make sure each pose belongs to the right person before scoring it.
            var poses = poses
            var swaps: [(Int, Int)] = []
            // One Vision pass: the identity check and Funny Faces share the same face landmarks.
            let pass = VisionJobs.FramePass(image)
            if refs.count >= 2 {
                let faces = VisionJobs.faceSignatures(pass: pass, poses: poses)
                swaps = IdentityCheck.swaps(faces: faces, refs: refs)
                for (x, y) in swaps {
                    let px = poses[x]
                    poses[x] = poses[y]
                    poses[y] = px
                }
            }
            let outlines = needsOutlines ? VisionJobs.personOutlines(pass: pass, poses: poses) : [:]
            let faces = needsFaces ? VisionJobs.readFaces(pass: pass, poses: poses) : [:]
            DispatchQueue.main.async {
                // Dropped if the round was thrown away meanwhile, or the timeout already scored it.
                guard self.pendingJudging?.generation == context.generation else { return }
                for (x, y) in swaps { self.tracker.swap(x, y) }
                if needsFaces { context.mode.setFaces(faces) }
                self.finishJudging(outlines: outlines, poses: poses, context: context)
            }
        }
    }

    private func finishJudging(outlines: [Int: [CGPoint]], poses: [Int: Pose], context: JudgingContext) {
        // Only the first finisher (the judging pass or its timeout) scores, and only while its
        // round is still the round being played.
        guard pendingJudging?.generation == context.generation, context.generation == judgingGeneration else { return }
        judging = false
        pendingJudging = nil
        var results = context.mode.judge(poses: poses, outlines: outlines, players: context.players, settings: context.settings)
        var anyHit = false
        for i in players.indices {
            let id = players[i].id
            guard var r = results[id] else { players[i].lastDelta = 0; continue }
            // Every game scores a round from 0 to 10 (Kelvin, 2026-12-11: "Review all point systems and make
            // sure they make sense"). Three clean rounds in a row add a +5 "On fire" bonus.
            let raw = r.lines.reduce(0) { $0 + $1.points }
            r.delta = Judge.capped(r.delta)
            // The points screen's lines add up to the round's points: a line for the 0-to-10 limit when it
            // kicks in, and the note as the one line of a game that gave none.
            if r.lines.isEmpty {
                r.lines = [ScoreLine(r.note.isEmpty ? "Round points" : r.note, r.delta, symbol: "star.fill")]
            } else if raw > r.delta {
                r.lines.append(ScoreLine("A round is worth 10 at most", r.delta - raw, symbol: "10.circle.fill"))
            } else if raw < r.delta {
                r.lines.append(ScoreLine("A round never goes below 0", r.delta - raw, symbol: "0.circle.fill"))
            }
            r.bonus = 0
            if r.streakEligible {
                if r.clean {
                    players[i].cleanStreak += 1
                    if players[i].cleanStreak >= 3 {
                        r.bonus = Self.fireBonus
                        r.note += " On fire!"
                        r.lines.append(ScoreLine("3 clean rounds in a row", Self.fireBonus, symbol: "flame.fill"))
                        players[i].cleanStreak = 0
                    }
                } else {
                    players[i].cleanStreak = 0
                    anyHit = true
                }
            }
            r.total = r.delta + r.bonus
            players[i].score += r.total
            players[i].lastDelta = r.total
            results[id] = r
        }
        items = context.mode.items(phase: .frozen, progress: 1)
        let snap = Snapshot(image: context.image, items: items, poses: poses, results: results, title: "\(context.title) · Round \(context.round + 1)")
        snapshot = snap
        snapshots.append(snap)
        if snapshots.count > 30 { snapshots.removeFirst() }
        enter(.reveal)
        banner = ""
        if anyHit {
            SoundFX.shared.hit()
            if context.settings.announcer { SoundFX.shared.say(["Ouch!", "Oops!", "Gotcha!"].randomElement()!) }
        } else {
            SoundFX.shared.chime()
            if context.settings.announcer { SoundFX.shared.say("Clean!") }
        }
    }

    /// "Joooom... SNAP!" (Kelvin, 2026-12-11): through the live part the word stretches an "o" at a time towards
    /// the snapshot, instead of a 3-2-1 countdown and a GO! in the middle of the screen. 0...1, or nil when it
    /// isn't showing (outside the live part, or before a game's `jomFrom`).
    var jomStretch: Double? {
        guard phase == .live else { return nil }
        let from = max(0, min(mode.jomFrom, phaseDuration - 0.6))
        guard elapsed >= from else { return nil }
        return min(1, (elapsed - from) / max(0.3, phaseDuration - from))
    }

    /// How many "o"s "Joooom" grows (each one plays a note).
    static let jomSteps = 12

    /// Statue Tag: stops the music while a watcher looks and starts it again when they all look away.
    private func followFreeze() {
        guard let f = mode.freezing, f != musicFrozen else { return }
        musicFrozen = f
        updateMusic()
    }

    private func showScoreboard() {
        scoreboardOrder = players.sorted { ($0.score - $0.lastDelta) > ($1.score - $1.lastDelta) }.map(\.id)
        enter(.scoreboard)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            withAnimation(.spring(response: 0.6, dampingFraction: 0.7)) {
                self.scoreboardOrder = self.players.sorted { $0.score > $1.score }.map(\.id)
            }
        }
    }

    /// Points for three clean rounds in a row.
    static let fireBonus = 5

    private func nextRound() {
        round += 1
        if round >= totalRounds {
            endMatch()
        } else if isParty && round % partyRoundsEach == 0 && partyIndex + 1 < partyQueue.count {
            // Next party game.
            partyIndex += 1
            mode = partyQueue[partyIndex].make()
            stage = GameStage(kind: mode.kind, index: partyStage(mode.kind))
            items = []
            snapshot = nil
            banner = mode.kind.title
            enter(.modeIntro)
            if settings.announcer { SoundFX.shared.say("Next up, \(mode.kind.title)!") }
        } else {
            startRound()
        }
    }

    // MARK: - Stage stars

    /// Stars (1 to 3) per game and stage, kept on the phone (see StageStars).
    @Published private(set) var stageStars: [ModeKind: [Int: Int]] = StageStars.load()
    /// Stars earned in the match that just ended (not in Party mode).
    @Published private(set) var lastStars: Int?

    /// Players who were actually here for the match: seen since it started and not gone for over
    /// half a minute at the end. Someone who walked off keeps their slot and score on the results
    /// screen, but can't be crowned winner or earn the stage its stars from the sofa.
    var presentForResults: [Player] {
        let now = CACurrentMediaTime()
        return players.filter { $0.lastSeen >= matchStartedAt && now - $0.lastSeen <= 30 }
    }

    /// 3 stars when the best player averages 7 or more a round, 2 for 4 or more, otherwise 1.
    private func rateMatch() -> Int {
        let best = presentForResults.map(\.score).max() ?? 0
        let perRound = Double(best) / Double(max(1, totalRounds))
        return perRound >= 7 ? 3 : (perRound >= 4 ? 2 : 1)
    }

    func stars(_ stage: GameStage) -> Int { stageStars[stage.kind]?[stage.index] ?? 0 }

    /// The stage after the one just played, for the results screen (not in Party mode).
    var nextStage: GameStage? { isParty ? nil : stage.next }

    /// Party mode's stage for a game: the first one without stars yet (the last one once all have stars).
    private func partyStage(_ kind: ModeKind) -> Int {
        let got = stageStars[kind] ?? [:]
        return (0..<GameStage.count).first { (got[$0] ?? 0) == 0 } ?? GameStage.count - 1
    }

    func endMatch() {
        items = []
        snapshot = nil
        isPaused = false
        invalidateJudging()
        scoreboardOrder = players.sorted { $0.score > $1.score }.map(\.id)
        if !isParty && stage.kind == mode.kind {
            let got = rateMatch()
            lastStars = got
            if got > stars(stage) {
                stageStars[stage.kind, default: [:]][stage.index] = got
                StageStars.save(stageStars[stage.kind] ?? [:], for: stage.kind)
            }
        } else {
            lastStars = nil
        }
        enter(.results)
        if let w = presentForResults.max(by: { $0.score < $1.score }) {
            SoundFX.shared.chime()
            if settings.announcer { SoundFX.shared.say("Player \(w.id + 1) wins!") }
        }
    }

    // MARK: - Host controls

    static let pauseHold = 2.0
    /// Who paused (shown on the pause screen so everyone knows why the game stopped).
    @Published private(set) var pausedBy: String?

    func pause(by who: String = "the phone") {
        // Not on the frozen snapshot: judging is already running, and pausing there would strand
        // the round between the shutter and the points.
        guard phase.inRound, phase != .snapshot, !isPaused else { return }
        isPaused = true
        pausedBy = who
        Diagnostics.log("Paused")
        pausedAt = CACurrentMediaTime()
        updateMusic()
        SoundFX.shared.chime()
        if settings.announcer { SoundFX.shared.say("Paused") }
    }

    /// How far the main player is through the pause gesture (0...1), for the on-screen "Pausing" meter.
    var pauseProgress: Double {
        guard !isPaused, [Phase.reveal, .scoreboard, .modeIntro].contains(phase), let host = mainPlayer else { return 0 }
        return holdProgress(.armsCrossed, player: host.id, hold: Self.pauseHold)
    }

    func resume() {
        guard isPaused else { return }
        Diagnostics.log("Resumed")
        isPaused = false
        phaseStart += CACurrentMediaTime() - pausedAt
        // Give the camera a moment to deliver a fresh frame before the watchdog calls it lost.
        frameGraceUntil = CACurrentMediaTime() + 1
        updateMusic()
    }

    /// Tabletop mode: game on the phone's front screen, back wide camera, mirrored, upper-body scoring.
    /// Asked for mid-round (the TV appearing or vanishing while people dodge), the switch waits for a
    /// calm screen: changing camera and scoring under the players would wreck the round.
    func setTabletop(_ on: Bool) {
        if [.telegraph, .live, .snapshot].contains(phase) {
            pendingTabletop = on
            return
        }
        applyTabletop(on)
    }

    private func applyTabletop(_ on: Bool) {
        pendingTabletop = nil
        guard on != settings.tabletop else { return }
        var s = settings
        s.tabletop = on
        if on {
            // Remember the TV choices tabletop is about to override, to put them back afterwards.
            preTabletop = (camera: settings.camera, mirror: settings.mirrorView, upperBody: settings.upperBodyOnly)
            s.camera = .ultraWide
            s.mirrorView = true
            s.upperBodyOnly = true
        } else if let pre = preTabletop {
            s.camera = pre.camera
            s.mirrorView = pre.mirror
            s.upperBodyOnly = pre.upperBody
            preTabletop = nil
        } else {
            // Tabletop was already on when the app started, so there is nothing remembered:
            // keep the camera and mirror as they are, just score whole bodies again.
            s.upperBodyOnly = false
        }
        // One settings change, so saving and any camera restart happen once, together.
        if s != settings { settings = s }
        DispatchQueue.main.async { OrientationLock.refresh() }
    }

    func togglePause() { isPaused ? resume() : pause(by: "the phone") }

    func skip() {
        // Skipping from the pause screen means "carry on": unpause first, or the next screen
        // would arrive still paused with its clock held.
        if isPaused { resume() }
        switch phase {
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
        guard let image = renderImage(snap) else { completion(false); return }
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

    /// The snapshot as a picture at the camera frame's own size and shape (1920 x 1080, or 1080 x 1920 when
    /// upright). SnapshotCard sizes everything from its height, so the layout matches the 1280 x 720 design.
    @MainActor
    func renderImage(_ snap: Snapshot) -> UIImage? {
        let upright = snap.image.height > snap.image.width
        let card = SnapshotCard(snapshot: snap, players: players, settings: settings)
            .frame(width: upright ? 720 : 1280, height: upright ? 1280 : 720)
        let renderer = ImageRenderer(content: card)
        renderer.scale = max(1, CGFloat(max(snap.image.width, snap.image.height)) / 1280)
        return renderer.uiImage
    }
}

#if DEBUG
// MARK: - Screenshot demo (Debug builds only)

/// Lets the simulator screenshot job show real screens without a camera. Started with the launch argument
/// `-JomSnapDemo <title|identify|controls|staging|stages|missing|results|players|settings|crashlog|crashtest|dodge|game|intro>`,
/// `-JomSnapDemoPortrait YES|NO` and optionally `-JomSnapDemoAspect <width / height>`, `-JomSnapDemoRound <0-based round>`
/// (dodge, game), `-JomSnapDemoMode <ModeKind raw value>` and `-JomSnapDemoStage <0-based stage>` (game, intro, stages),
/// `-JomSnapDemoFreeze <0...1>` (game: hold the round that far into its live part), `-JomSnapDemoHold snap|scoreboard`
/// with `-JomSnapDemoSnapAt <seconds>` (game: hold the SNAP! moment that long after the snap, or the points screen).
/// Never in Release builds.
enum ScreenshotDemo {
    static var scene: String? { UserDefaults.standard.string(forKey: "JomSnapDemo") }
    static var portrait: Bool { UserDefaults.standard.bool(forKey: "JomSnapDemoPortrait") }
    /// Letterbox the app to another screen shape (width / height), e.g. 1.42 for the iPhone Duo. 0 = off.
    static var aspect: Double { UserDefaults.standard.double(forKey: "JomSnapDemoAspect") }
    /// The Dodge & Grab round the dodge scene jumps to (0-based).
    static var round: Int { UserDefaults.standard.integer(forKey: "JomSnapDemoRound") }
    /// The game a game or stages scene shows (Dodge & Grab if none is given).
    static var mode: ModeKind { ModeKind(rawValue: UserDefaults.standard.string(forKey: "JomSnapDemoMode") ?? "") ?? .boxDodge }
    /// The stage a game scene plays (0-based).
    static var stage: Int { max(0, min(GameStage.count - 1, UserDefaults.standard.integer(forKey: "JomSnapDemoStage"))) }
    /// How far into the live part the game scene holds its round (0 = it plays on).
    static var freeze: Double { min(0.95, max(0, UserDefaults.standard.double(forKey: "JomSnapDemoFreeze"))) }
    /// "snap" holds the snapshot moment `snapAt` seconds after the snap; "scoreboard" holds the points screen.
    static var hold: String { UserDefaults.standard.string(forKey: "JomSnapDemoHold") ?? "" }
    static var snapAt: Double { max(0, UserDefaults.standard.double(forKey: "JomSnapDemoSnapAt")) }
    /// The dodge, game and intro scenes play the TV way: whole bodies, standing back from the camera.
    static var fullBody: Bool { scene == "dodge" || scene == "game" || scene == "intro" }

    /// The phone panel to open on launch, if any.
    static var panel: PanelPage? {
        switch scene {
        case "players": return .players
        case "settings", "crashlog": return .settings
        case "controls": return .home
        default: return nil
        }
    }

    /// "Who's playing?" (the controls scene shows it under the phone's Controls panel).
    static var identifying: Bool { scene == "identify" || scene == "controls" }
    /// The missing scene: the player on the right walks out of the camera a moment after the players lock.
    static var lockedAt: Double?
}

extension GameEngine {
    func startScreenshotDemo() {
        guard let scene = ScreenshotDemo.scene else { return }
        // The crash log card as it looks after a crash.
        if scene == "crashlog", Diagnostics.lastCrash == nil { Diagnostics.lastCrash = Date().addingTimeInterval(-3 * 60) }
        // Crashes on purpose (a Swift index error), so the screenshot job can check the crash log catches it.
        if scene == "crashtest" {
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                let empty: [Int] = []
                Diagnostics.log("Crash test: reading past the end of an empty list")
                _ = empty[ScreenshotDemo.round + 1]
            }
        }
        var s = settings
        s.tabletop = !ScreenshotDemo.fullBody
        s.mirrorView = true
        s.upperBodyOnly = !ScreenshotDemo.fullBody
        s.tabletopOrientation = ScreenshotDemo.portrait ? .portrait : .landscape
        settings = s
        DispatchQueue.main.async { OrientationLock.refresh() }
        seedDemoProfiles()
        guard ["identify", "controls", "staging", "stages", "missing", "results", "dodge", "game", "intro"].contains(scene) else { return }
        startIdentify()
        let started = CACurrentMediaTime()
        var named = false
        let t = Timer(timeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
            guard let self else { return }
            let time = CACurrentMediaTime() - started
            self.demoFrame(time: time)
            // Put a saved player on each body once they show up, like the face match would: left to right
            // Arjun, Mei (the main player, in the middle) and Sofia. On "Who's playing?" the one on the right
            // is someone with no saved profile instead.
            if !named && self.players.count >= 3 {
                named = true
                let profs = ProfileStore.shared.profiles
                let byX = self.players.sorted { ($0.pose?.center.x ?? 0) < ($1.pose?.center.x ?? 0) }
                for (i, p) in byX.prefix(3).enumerated() where i < profs.count {
                    if ScreenshotDemo.identifying && i == 2 {
                        // Three looks at a face that matches nobody: "Not a player yet".
                        self.setupPrints[p.id] = Array(repeating: [Float](repeating: 0.1, count: 8), count: 3)
                    } else {
                        self.setProfile(profs[[1, 0, 2][i]].id, for: p.id)
                    }
                }
                guard !ScreenshotDemo.identifying else { return }
                self.lockPlayers()
                ScreenshotDemo.lockedAt = CACurrentMediaTime()
                if scene == "results" { self.demoResults() }
                if scene == "dodge" { self.demoGame(GameStage(kind: .boxDodge, index: 3)) }
                if scene == "game" { self.demoGame(GameStage(kind: ScreenshotDemo.mode, index: ScreenshotDemo.stage)) }
                // The get-ready card (how to play, the stage and its twist), left up.
                if scene == "intro" { self.pick(stage: GameStage(kind: ScreenshotDemo.mode, index: ScreenshotDemo.stage)) }
                if scene == "stages" { self.openStages(ScreenshotDemo.mode) }
            }
        }
        RunLoop.main.add(t, forMode: .common)
    }

    /// Jumps into a round of a game's stage after a short get-ready screen.
    private func demoGame(_ stage: GameStage) {
        pick(stage: stage)
        guard phase == .modeIntro else { return }
        round = min(max(0, ScreenshotDemo.round), totalRounds - 1)
        // Not straight away: the first spoken line and the music starting can hold the main thread for a few
        // seconds in the simulator, and the whole first round then went by unseen.
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
            guard let self, self.phase == .modeIntro else { return }
            self.startRound()
        }
    }

    /// Jumps to the end of a Funny Faces match with made-up scores.
    private func demoResults() {
        guard someoneHere() else { return }
        startMatch(.funnyFaces)
        for (i, score) in [14, 21, 9].enumerated() where i < players.count { players[i].score = score }
        endMatch()
    }

    /// Sample players, using the crew art as their photos.
    private func seedDemoProfiles() {
        let store = ProfileStore.shared
        guard store.profiles.isEmpty else { return }
        for (name, art) in [("Mei", "CrewFox"), ("Arjun", "CrewGreen"), ("Sofia", "CrewPurple"), ("Ben", "CrewPanda"), ("Aiko", "CrewChick"), ("Leo", "CrewPink")] {
            if let img = UIImage(named: art)?.cgImage { _ = store.add(name: name, photo: img, signatures: []) }
        }
    }

    /// A plain room picture plus three people standing in it. The middle one is the main player,
    /// holding their right hand on the third game tile.
    private func demoFrame(time: Double) {
        let portrait = ScreenshotDemo.portrait
        let size = portrait ? CGSize(width: 720, height: 1280) : CGSize(width: 1280, height: 720)
        let image = Self.demoRoom(size)
        let xs: [CGFloat] = portrait ? [0.22, 0.5, 0.78] : [0.25, 0.5, 0.75]
        // Who's playing: on Let's play!. Staging: on the middle game. Results: on Play again (the first tile).
        let target: CGPoint
        switch phase {
        case .identify: target = portrait ? CGPoint(x: 0.5, y: 0.19) : CGPoint(x: 0.5, y: 0.27)
        case .results: target = portrait ? CGPoint(x: 0.33, y: 0.18) : CGPoint(x: 0.35, y: 0.27)
        default: target = portrait ? CGPoint(x: 0.66, y: 0.18) : CGPoint(x: 0.5, y: 0.27)
        }
        // Never long enough to pick it.
        let onTile = time.truncatingRemainder(dividingBy: 4.0) < pickHold * 0.8
        var poses: [Pose] = []
        // The missing scene: the player on the right steps out of view a second after the players lock.
        let gone = ScreenshotDemo.scene == "missing" && (ScreenshotDemo.lockedAt.map { CACurrentMediaTime() - $0 > 1 } ?? false)
        // Statue Tag: everyone dances while the watchers look away (a hop, arms up and down, a side-to-side
        // groove), and stands still while one looks, except the player on the right, who keeps wiggling.
        let statue = mode.kind == .statueTag && (phase == .telegraph || phase == .live)
        let frozen = mode.freezing == true
        for (i, x) in xs.enumerated() where !(gone && i == 2) {
            if ScreenshotDemo.fullBody {
                if statue && (!frozen || i == 2) {
                    poses.append(Self.demoFullPose(x: x, dance: frozen ? 2 : i, time: time))
                } else {
                    // Swaying a little, like people waiting for the snap.
                    poses.append(Self.demoFullPose(x: x + 0.015 * CGFloat(sin(time * 1.3 + Double(i) * 2))))
                }
            } else {
                poses.append(Self.demoPose(x: x, portrait: portrait, point: i == 1 && onTile ? target : nil))
            }
        }
        ingest(image, poses, 0.6, capturedAt: CACurrentMediaTime())
    }

    /// A whole standing body in a landscape camera picture, about three quarters of the picture tall. `dance`
    /// moves it: 0 hops every second and a half, 1 waves both arms up and down, 2 grooves side to side.
    private static func demoFullPose(x: CGFloat, dance: Int? = nil, time: Double = 0) -> Pose {
        var lift: CGFloat = 0, sway: CGFloat = 0, up: CGFloat = 0
        switch dance {
        case 0: lift = time.truncatingRemainder(dividingBy: 1.5) < 0.35 ? 0.12 : 0
        case 1: up = CGFloat(0.5 + 0.5 * sin(time * 8))
        case 2: sway = 0.04 * CGFloat(sin(time * 7))
        default: break
        }
        let x = x + sway
        func y(_ v: CGFloat) -> CGFloat { v - lift }
        // Arms from hanging down (up = 0) to straight up over the head (up = 1).
        let elbowY = 0.41 - up * 0.27, wristY = 0.52 - up * 0.44
        let p: [Joint: CGPoint] = [
            .nose: CGPoint(x: x, y: y(0.2)), .leftEye: CGPoint(x: x + 0.008, y: y(0.19)), .rightEye: CGPoint(x: x - 0.008, y: y(0.19)),
            .leftEar: CGPoint(x: x + 0.018, y: y(0.195)), .rightEar: CGPoint(x: x - 0.018, y: y(0.195)),
            .neck: CGPoint(x: x, y: y(0.27)),
            .leftShoulder: CGPoint(x: x + 0.045, y: y(0.28)), .rightShoulder: CGPoint(x: x - 0.045, y: y(0.28)),
            .leftElbow: CGPoint(x: x + 0.06, y: y(elbowY)), .rightElbow: CGPoint(x: x - 0.06, y: y(elbowY)),
            .leftWrist: CGPoint(x: x + 0.065, y: y(wristY)), .rightWrist: CGPoint(x: x - 0.065, y: y(wristY)),
            .root: CGPoint(x: x, y: y(0.53)), .leftHip: CGPoint(x: x + 0.03, y: y(0.53)), .rightHip: CGPoint(x: x - 0.03, y: y(0.53)),
            .leftKnee: CGPoint(x: x + 0.032, y: y(0.72)), .rightKnee: CGPoint(x: x - 0.032, y: y(0.72)),
            .leftAnkle: CGPoint(x: x + 0.034, y: y(0.9)), .rightAnkle: CGPoint(x: x - 0.034, y: y(0.9)),
        ]
        return Pose(points: p)
    }

    private static var roomCache: [CGFloat: CGImage] = [:]

    private static func demoRoom(_ size: CGSize) -> CGImage {
        if let c = roomCache[size.width] { return c }
        let fmt = UIGraphicsImageRendererFormat()
        fmt.scale = 1
        let img = UIGraphicsImageRenderer(size: size, format: fmt).image { ctx in
            let cg = ctx.cgContext
            let colors = [UIColor(red: 0.55, green: 0.47, blue: 0.4, alpha: 1).cgColor,
                          UIColor(red: 0.32, green: 0.27, blue: 0.24, alpha: 1).cgColor] as CFArray
            let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1])!
            cg.drawLinearGradient(g, start: .zero, end: CGPoint(x: 0, y: size.height), options: [])
            UIColor(red: 0.25, green: 0.2, blue: 0.17, alpha: 1).setFill()
            cg.fill(CGRect(x: 0, y: size.height * 0.78, width: size.width, height: size.height * 0.22))
        }
        let c = img.cgImage!
        roomCache[size.width] = c
        return c
    }

    /// An upper-body pose in camera-picture units. With `point`, the main hand reaches to that spot.
    private static func demoPose(x: CGFloat, portrait: Bool, point: CGPoint?) -> Pose {
        let u: CGFloat = portrait ? 0.09 : 0.16        // shoulder half-width
        let v: CGFloat = portrait ? 0.07 : 0.12        // vertical unit
        let top: CGFloat = portrait ? 0.55 : 0.5
        var p: [Joint: CGPoint] = [
            .nose: CGPoint(x: x, y: top), .leftEye: CGPoint(x: x + u * 0.15, y: top - v * 0.15),
            .rightEye: CGPoint(x: x - u * 0.15, y: top - v * 0.15),
            .leftEar: CGPoint(x: x + u * 0.35, y: top - v * 0.05), .rightEar: CGPoint(x: x - u * 0.35, y: top - v * 0.05),
            .neck: CGPoint(x: x, y: top + v * 0.9),
            .leftShoulder: CGPoint(x: x + u, y: top + v), .rightShoulder: CGPoint(x: x - u, y: top + v),
            .leftElbow: CGPoint(x: x + u * 1.2, y: top + v * 2.2), .rightElbow: CGPoint(x: x - u * 1.2, y: top + v * 2.2),
            .leftWrist: CGPoint(x: x + u * 1.1, y: top + v * 3.2), .rightWrist: CGPoint(x: x - u * 1.1, y: top + v * 3.2),
            .root: CGPoint(x: x, y: top + v * 3.6),
            .leftHip: CGPoint(x: x + u * 0.6, y: top + v * 3.6), .rightHip: CGPoint(x: x - u * 0.6, y: top + v * 3.6),
        ]
        if let point {
            // The picture is mirrored, so Vision's "left" is the player's right hand.
            let elbow = CGPoint(x: point.x + u * 0.5, y: point.y + v * 1.6)
            p[.leftElbow] = elbow
            p[.leftWrist] = CGPoint(x: point.x + (elbow.x - point.x) * 0.23, y: point.y + (elbow.y - point.y) * 0.23)
        }
        return Pose(points: p)
    }
}
#endif
