import AVFoundation
import UIKit

/// Background music: every screen has its own looping track, and changes crossfade on two player decks.
///
/// Each file holds one seamless loop of `frames` frames (44.1 kHz stereo AAC) with `pre` frames of wrap-around
/// context on both sides: the end of the loop before it, the start of the loop after it. Playing
/// [pre, pre + frames) over and over is then click-free however many AAC priming frames the decoder strips,
/// because any `frames`-long window of the file is one whole loop. The tracks are CC0 music from OpenGameArt
/// (credits in docs/HANDOFF.md), cut to whole bars and evened out to about -16 LUFS by tools/make_music.py.
final class Music: ObservableObject {
    static let shared = Music()

    enum Track: String {
        case title = "MusicTitle", lobby = "MusicLobby", factory = "MusicFactory", house = "MusicHouse"
        case awake = "MusicAwake", boss = "MusicBoss", results = "MusicResults", fanfare = "MusicFanfare"

        /// Frames in one loop (the whole sting for the fanfare), as tools/make_music.py printed them.
        var frames: AVAudioFrameCount {
            switch self {
            case .title: return 2_581_463
            case .lobby: return 2_822_208
            case .factory: return 5_181_750
            case .house: return 2_976_750
            case .awake: return 2_527_330
            case .boss: return 5_443_008
            case .results: return 9_851_940
            case .fanfare: return 166_125
            }
        }
    }

    /// Music on or off (Settings). Stored on its own so it survives a settings reset.
    @Published var enabled: Bool {
        didSet {
            guard enabled != oldValue else { return }
            UserDefaults.standard.set(enabled, forKey: Self.enabledKey)
            reload(fade: 0.6)
        }
    }

    private static let enabledKey = "JomSnap.music"
    private static let pre: AVAudioFramePosition = 8192
    /// Overall music level, under the sound effects and the announcer.
    private static let master: Float = 0.5

    private let engine = AVAudioEngine()
    private let decks = [AVAudioPlayerNode(), AVAudioPlayerNode()]
    private let format = AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 2)!
    /// The deck playing (or about to play) the current track.
    private var live = 0
    /// Bumped whenever a deck is stopped, so callbacks from what it played before are ignored.
    private var generation = [0, 0]
    private var volume: [Float] = [0, 0]
    private var target: [Float] = [0, 0]
    private var step: [Float] = [0, 0]
    private var stopWhenSilent = [false, false]
    private var fadeTimer: Timer?

    // What the game asked for.
    private(set) var track: Track?
    private var level: Float = 1
    private var held = false
    private var voiceDucked = false
    /// Another app (Spotify, Apple Music) is playing: the game's own music stays quiet.
    private var othersPlaying = false
    /// The track the live deck has loaded, or nil when nothing is scheduled.
    private var loaded: Track?

    private init() {
        enabled = UserDefaults.standard.object(forKey: Self.enabledKey) as? Bool ?? true
        _ = SoundFX.shared   // Sets up the shared audio session: playback, mixing with other apps.
        for d in decks {
            engine.attach(d)
            engine.connect(d, to: engine.mainMixerNode, format: format)
            d.volume = 0
        }
        othersPlaying = AVAudioSession.sharedInstance().secondaryAudioShouldBeSilencedHint
        let nc = NotificationCenter.default
        // AirPlay, headphones and calls change or stop the audio hardware; the engine stops and needs a restart.
        nc.addObserver(forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main) { [weak self] _ in
            self?.reload(fade: 0.4)
        }
        nc.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] note in
            guard let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
                  AVAudioSession.InterruptionType(rawValue: raw) == .ended else { return }
            self?.reload(fade: 0.6)
        }
        nc.addObserver(forName: AVAudioSession.silenceSecondaryAudioHintNotification, object: nil, queue: .main) { [weak self] note in
            guard let self, let raw = note.userInfo?[AVAudioSessionSilenceSecondaryAudioHintTypeKey] as? UInt,
                  let type = AVAudioSession.SilenceSecondaryAudioHintType(rawValue: raw) else { return }
            self.othersPlaying = type == .begin
            self.reload(fade: 0.6)
        }
        nc.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
            guard let self else { return }
            let others = AVAudioSession.sharedInstance().secondaryAudioShouldBeSilencedHint
            if others != self.othersPlaying || !self.engine.isRunning {
                self.othersPlaying = others
                self.reload(fade: 0.6)
            }
        }
    }

    // MARK: - What the game calls

    /// Asks for a track (nil for silence) at a level (1 = normal, lower to duck it).
    /// `intro` plays once first, on the same deck, with no gap (the results fanfare).
    /// `held` stops the music where it is, like musical statues, and the next un-held cue carries on from there.
    func cue(_ newTrack: Track?, intro: Track? = nil, level newLevel: Float = 1, held newHeld: Bool = false) {
        level = newLevel
        if newTrack != track {
            track = newTrack
            held = newHeld
            switchTrack(intro: intro, fade: intro == nil ? 0.8 : 0.25)
            return
        }
        if newHeld != held {
            held = newHeld
            if loaded != nil { newHeld ? hold() : unhold() }
            return
        }
        fade(live, to: audibleLevel, over: 0.4)
    }

    /// Lowers the music while the announcer speaks.
    func duckForVoice(_ on: Bool) {
        guard on != voiceDucked else { return }
        voiceDucked = on
        if !held { fade(live, to: audibleLevel, over: on ? 0.15 : 0.6) }
    }

    // MARK: - Decks

    private var wanted: Bool { enabled && !othersPlaying && track != nil }

    private var audibleLevel: Float {
        guard wanted, !held else { return 0 }
        return Self.master * level * (voiceDucked ? 0.6 : 1)
    }

    /// Starts the current track from its top, or stops the music when it isn't wanted.
    private func reload(fade seconds: Double) {
        switchTrack(intro: nil, fade: seconds, restart: true)
    }

    private func switchTrack(intro: Track?, fade seconds: Double, restart: Bool = false) {
        let old = live
        if restart || !engine.isRunning {
            // After the engine stops, its decks have lost what was scheduled: start over cleanly.
            stopDeck(1 - old)
            if !engine.isRunning { stopDeck(old) }
        }
        fade(old, to: 0, over: seconds, thenStop: true)
        guard wanted, let track, startEngine(), let file = open(track) else {
            loaded = nil
            return
        }
        let deck = 1 - old
        stopDeck(deck)
        let gen = generation[deck]
        if let intro, let f = open(intro) {
            decks[deck].scheduleSegment(f, startingFrame: Self.pre, frameCount: count(intro, f), at: nil)
        }
        // Two loops queued ahead; each one used up queues the next.
        scheduleLoop(deck, file, track, gen)
        scheduleLoop(deck, file, track, gen)
        live = deck
        loaded = track
        // A fanfare starts at full level; everything else fades in.
        volume[deck] = intro != nil ? audibleLevel : 0
        decks[deck].volume = volume[deck]
        if !held { decks[deck].play() }
        fade(deck, to: audibleLevel, over: intro != nil ? 0 : seconds)
    }

    private func hold() {
        volume[live] = 0
        target[live] = 0
        decks[live].volume = 0
        decks[live].pause()
    }

    private func unhold() {
        guard startEngine() else { return }
        decks[live].play()
        fade(live, to: audibleLevel, over: 0.15)
    }

    private func startEngine() -> Bool {
        if engine.isRunning { return true }
        engine.prepare()
        do {
            try engine.start()
        } catch {
            Diagnostics.log("Music: the audio engine won't start (\(error.localizedDescription))")
            return false
        }
        return true
    }

    private func open(_ t: Track) -> AVAudioFile? {
        guard let url = Bundle.main.url(forResource: t.rawValue, withExtension: "m4a") else { return nil }
        return try? AVAudioFile(forReading: url)
    }

    /// The loop length, clipped to the file in case a decoder reports it shorter.
    private func count(_ t: Track, _ f: AVAudioFile) -> AVAudioFrameCount {
        AVAudioFrameCount(max(0, min(AVAudioFramePosition(t.frames), f.length - Self.pre)))
    }

    private func scheduleLoop(_ deck: Int, _ file: AVAudioFile, _ t: Track, _ gen: Int) {
        let frames = count(t, file)
        guard frames > 0 else { return }
        decks[deck].scheduleSegment(file, startingFrame: Self.pre, frameCount: frames, at: nil,
                                    completionCallbackType: .dataConsumed) { [weak self] _ in
            DispatchQueue.main.async {
                guard let self, self.generation[deck] == gen else { return }
                self.scheduleLoop(deck, file, t, gen)
            }
        }
    }

    private func stopDeck(_ d: Int) {
        generation[d] += 1
        decks[d].stop()
        volume[d] = 0
        target[d] = 0
        decks[d].volume = 0
        stopWhenSilent[d] = false
        if d == live { loaded = nil }
    }

    // MARK: - Fades

    private func fade(_ d: Int, to value: Float, over seconds: Double, thenStop: Bool = false) {
        target[d] = value
        stopWhenSilent[d] = thenStop && value == 0
        if seconds <= 0 || volume[d] == value {
            volume[d] = value
            decks[d].volume = value
            if stopWhenSilent[d] && value == 0 { stopDeck(d) }
            return
        }
        step[d] = abs(value - volume[d]) / Float(max(1, seconds * 30))
        if fadeTimer == nil {
            let t = Timer(timeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in self?.fadeTick() }
            RunLoop.main.add(t, forMode: .common)
            fadeTimer = t
        }
    }

    private func fadeTick() {
        var busy = false
        for d in 0..<2 where volume[d] != target[d] {
            volume[d] = volume[d] < target[d] ? min(target[d], volume[d] + step[d]) : max(target[d], volume[d] - step[d])
            decks[d].volume = volume[d]
            if volume[d] != target[d] { busy = true } else if volume[d] == 0 && stopWhenSilent[d] { stopDeck(d) }
        }
        if !busy {
            fadeTimer?.invalidate()
            fadeTimer = nil
        }
    }
}
