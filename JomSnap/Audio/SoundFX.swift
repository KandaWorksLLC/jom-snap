import AVFoundation

/// Small synthesized sound effects (the music is in `Music`). Each sound is built once and reused, so playing
/// one doesn't compute samples on the main thread.
final class SoundFX {
    static let shared = SoundFX()

    private let engine = AVAudioEngine()
    private var players: [AVAudioPlayerNode] = []
    private var next = 0
    private let format = AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 1)!
    private let speech = AVSpeechSynthesizer()
    private let announcerDuck = AnnouncerDuck()
    private let synthQueue = DispatchQueue(label: "jomsnap.sfx", qos: .userInitiated)
    /// The engine wouldn't start last time, so the log notes it once rather than for every sound.
    private var startFailed = false

    enum Wave { case sine, square, noise }

    /// One synthesized sound: a sweep from f0 to f1 Hz.
    private struct Recipe: Hashable {
        let f0: Double, f1: Double, duration: Double
        let volume: Float
        var wave: Wave = .sine
    }

    private static let tickSound = Recipe(f0: 1200, f1: 1200, duration: 0.05, volume: 0.2, wave: .square)
    private static let hitSound = Recipe(f0: 380, f1: 120, duration: 0.35, volume: 0.35, wave: .square)
    private static let goodSound = Recipe(f0: 660, f1: 990, duration: 0.18, volume: 0.25)
    private static let chimeA = Recipe(f0: 880, f1: 880, duration: 0.15, volume: 0.25)
    private static let chimeB = Recipe(f0: 1320, f1: 1320, duration: 0.25, volume: 0.25)
    private static let kick = Recipe(f0: 150, f1: 45, duration: 0.14, volume: 0.45)
    private static let click = Recipe(f0: 1800, f1: 1800, duration: 0.04, volume: 0.15, wave: .square)
    private static let fixed = [tickSound, hitSound, goodSound, chimeA, chimeB, kick, click]

    /// Every fixed sound, built once at launch. The riser's length changes every round, so it isn't here.
    private var cache: [Recipe: AVAudioPCMBuffer] = [:]
    /// The layered sounds (see `Effect`), also built once at launch.
    private var effects: [Effect: AVAudioPCMBuffer] = [:]
    /// "Joooom": one note for each "o", up a major scale. Boss Battle's "Ohhhhh" charges up with buzzes instead.
    private var jomNotes: [AVAudioPCMBuffer] = []
    private var chargeNotes: [AVAudioPCMBuffer] = []

    private init() {
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, options: [.mixWithOthers])
        try? AVAudioSession.sharedInstance().setActive(true)
        // Six voices: Statue Tag's points, the "Joooom" notes and the cues can overlap.
        for _ in 0..<6 {
            let p = AVAudioPlayerNode()
            engine.attach(p)
            engine.connect(p, to: engine.mainMixerNode, format: format)
            players.append(p)
        }
        try? engine.start()
        // Folding the iPhone Duo, AirPlay and headphones change the audio hardware, which stops the engine.
        // Stop the players too, so the next sound starts its player again from a clean state.
        NotificationCenter.default.addObserver(forName: .AVAudioEngineConfigurationChange, object: engine,
                                               queue: .main) { [weak self] _ in
            self?.players.forEach { $0.stop() }
        }
        speech.delegate = announcerDuck
        for r in Self.fixed { cache[r] = Self.synth(format: format, r) }
        for e in Effect.allCases { effects[e] = buffer(Self.render(e)) }
        jomNotes = (0...GameEngine.jomSteps).compactMap { buffer(Self.jomNote($0)) }
        chargeNotes = (0...GameEngine.jomSteps).compactMap { buffer(Self.chargeNote($0)) }
    }

    private func buffer(_ tape: Tape) -> AVAudioPCMBuffer? {
        let n = AVAudioFrameCount(tape.s.count)
        guard n > 0, let buf = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: n), let data = buf.floatChannelData?[0] else { return nil }
        buf.frameLength = n
        for i in 0..<tape.s.count { data[i] = tape.s[i] }
        return buf
    }

    private func sound(_ r: Recipe) -> AVAudioPCMBuffer? {
        if let b = cache[r] { return b }
        let b = Self.synth(format: format, r)
        cache[r] = b
        return b
    }

    private static func synth(format: AVAudioFormat, _ r: Recipe) -> AVAudioPCMBuffer? {
        let (f0, f1, duration, volume, wave) = (r.f0, r.f1, r.duration, r.volume, r.wave)
        let frames = AVAudioFrameCount(duration * format.sampleRate)
        guard let buf = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames), let data = buf.floatChannelData?[0] else { return nil }
        buf.frameLength = frames
        var phase = 0.0
        let sr = format.sampleRate
        for i in 0..<Int(frames) {
            let t = Double(i) / Double(frames)
            let f = f0 + (f1 - f0) * t
            phase += 2 * .pi * f / sr
            var s: Double
            switch wave {
            case .sine: s = sin(phase)
            case .square: s = sin(phase) >= 0 ? 0.6 : -0.6
            case .noise: s = Double.random(in: -1...1)
            }
            let attack = min(1, t * 40)
            let release = min(1, (1 - t) * 8)
            data[i] = Float(s * attack * release) * volume
        }
        return buf
    }

    private func play(_ buf: AVAudioPCMBuffer?) {
        guard let buf else { return }
        // Starting a player while the engine is stopped raises an exception that ends the app, and the engine
        // stops whenever the audio hardware changes (see init). If it won't start again, skip the sound.
        if !engine.isRunning {
            engine.prepare()
            do {
                try engine.start()
                startFailed = false
            } catch {
                if !startFailed { Diagnostics.log("Sound effects: the audio engine won't start (\(error.localizedDescription))") }
                startFailed = true
                return
            }
        }
        let p = players[next]
        next = (next + 1) % players.count
        p.scheduleBuffer(buf, at: nil, options: .interrupts, completionHandler: nil)
        if !p.isPlaying { p.play() }
    }

    /// Rising warning sound during the telegraph beat. Its length changes every round, so it is built off the
    /// main thread each time (a few milliseconds) and played when ready.
    func riser(duration: Double) {
        let format = self.format
        synthQueue.async {
            let buf = Self.synth(format: format, Recipe(f0: 300, f1: 900, duration: max(0.3, duration), volume: 0.18))
            DispatchQueue.main.async { self.play(buf) }
        }
    }
    func tick() { play(sound(Self.tickSound)) }
    /// SNAP!: a camera taking the picture.
    func shutter() { play(effects[.shutter]) }
    /// Boss Battle's SNAP!: a lightning strike, gentle enough for kids.
    func thunder() { play(effects[.thunder]) }
    /// Boss Battle: a weak spot punched.
    func zap() { play(effects[.zap]) }
    /// The "o" number `step` of "Joooom" (0 to GameEngine.jomSteps).
    func jom(_ step: Int) {
        guard !jomNotes.isEmpty else { return }
        play(jomNotes[max(0, min(jomNotes.count - 1, step))])
    }
    /// The "h" number `step` of Boss Battle's "Ohhhhh": the storm charging up.
    func charge(_ step: Int) {
        guard !chargeNotes.isEmpty else { return }
        play(chargeNotes[max(0, min(chargeNotes.count - 1, step))])
    }
    /// Statue Tag: every watcher has turned away again, so dance (a slide whistle going up).
    func dance() { play(effects[.danceCue]) }
    /// Statue Tag: a watcher is looking, so freeze (a slide whistle going down, and a stop).
    func freeze() { play(effects[.freezeCue]) }
    /// Statue Tag: a watcher starts turning round ("uh-oh").
    func turning() { play(effects[.turning]) }
    /// Points won as they happen (Statue Tag's dance moves): a bigger jingle for more points.
    func plus(_ points: Int) { play(effects[points >= 3 ? .plusThree : (points == 2 ? .plusTwo : .plusOne)]) }
    /// Points lost as it happens (Statue Tag: moving while a watcher looks).
    func minus() { play(effects[.minus]) }
    func hit() { play(sound(Self.hitSound)) }
    func good() { play(sound(Self.goodSound)) }
    func chime() {
        play(sound(Self.chimeA))
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { self.play(self.sound(Self.chimeB)) }
    }

    /// Rhythm Dodge: a kick drum on every beat, a higher click on the first of each bar.
    func beat(accent: Bool) {
        play(sound(Self.kick))
        if accent { play(sound(Self.click)) }
    }

    func say(_ text: String, malay: Bool = false) {
        let u = AVSpeechUtterance(string: text)
        u.voice = (malay ? AVSpeechSynthesisVoice(language: "ms-MY") : nil) ?? AVSpeechSynthesisVoice(language: "en-GB")
        u.rate = 0.52
        u.pitchMultiplier = 1.15
        speech.speak(u)
    }
}

// MARK: - Layered sounds

extension SoundFX {
    /// Sounds made of several layers (clicks, noise, glides), drawn once at launch by `render`.
    enum Effect: CaseIterable {
        case shutter, thunder, zap, danceCue, freezeCue, turning, plusOne, plusTwo, plusThree, minus
    }

    fileprivate static func render(_ e: Effect) -> Tape {
        var t: Tape
        switch e {
        case .shutter:
            // A camera taking the picture: the shutter's "ka-chick" (two clicks with a little thump), then the
            // film winding on (Kelvin, 2026-12-11: "a sound effect ... like a camera taking a snapshot").
            t = Tape(0.5)
            t.noise(0, 0.03, volume: 0.55, decay: 0.006, highPass: 1500)
            t.tone(0, 0.05, f0: 2600, f1: 2300, volume: 0.1, decay: 0.01)
            t.tone(0, 0.07, f0: 130, f1: 60, volume: 0.35, decay: 0.02)
            t.noise(0.075, 0.03, volume: 0.45, decay: 0.008, highPass: 900)
            t.tone(0.075, 0.04, f0: 1900, f1: 1700, volume: 0.07, decay: 0.008)
            t.tone(0.075, 0.06, f0: 100, f1: 55, volume: 0.28, decay: 0.016)
            t.tone(0.16, 0.24, f0: 150, f1: 170, volume: 0.05, buzz: 0.8, wobble: 0.04, wobbleRate: 30)
            t.noise(0.16, 0.24, volume: 0.05, decay: 1, lowPass: 2500, attack: 0.02, wobble: 0.6, wobbleRate: 28)
            t.noise(0.42, 0.02, volume: 0.18, decay: 0.004, highPass: 2000)
            t.normalize(0.6)
        case .thunder:
            // A lightning strike: a bright zap and a crack, then a short, soft rumble, with sparkles on top so it
            // sounds like magic rather than a storm (Kelvin: "not too loud and scary for kids").
            t = Tape(1.5)
            t.tone(0, 0.18, f0: 1800, f1: 220, volume: 0.22, decay: 0.08, buzz: 0.6)
            t.noise(0.01, 0.12, volume: 0.5, decay: 0.025, highPass: 1200)
            t.noise(0.06, 0.08, volume: 0.3, decay: 0.02, highPass: 2000)
            t.noise(0.05, 1.4, volume: 0.42, decay: 0.4, lowPass: 160, attack: 0.06, wobble: 0.5, wobbleRate: 3.3)
            for (k, f) in [2637.0, 3136, 3520].enumerated() {
                t.tone(0.14 + Double(k) * 0.07, 0.25, f0: f, f1: f, volume: 0.05, decay: 0.06)
            }
            t.normalize(0.5)
        case .zap:
            t = Tape(0.2)
            t.tone(0, 0.16, f0: 2200, f1: 400, volume: 0.25, decay: 0.07, buzz: 0.5)
            t.noise(0, 0.05, volume: 0.2, decay: 0.012, highPass: 3000)
            t.normalize(0.4)
        case .danceCue:
            t = Tape(0.5)
            t.tone(0, 0.32, f0: 520, f1: 1560, volume: 0.25, wobble: 0.015, wobbleRate: 9)
            t.tone(0.3, 0.18, f0: 2093, f1: 2093, volume: 0.08, decay: 0.06)
            t.tone(0.34, 0.16, f0: 2637, f1: 2637, volume: 0.06, decay: 0.05)
            t.normalize(0.4)
        case .freezeCue:
            t = Tape(0.55)
            t.tone(0, 0.4, f0: 1560, f1: 480, volume: 0.25, wobble: 0.015, wobbleRate: 9)
            t.tone(0.4, 0.1, f0: 180, f1: 90, volume: 0.25, decay: 0.03)
            t.noise(0.4, 0.03, volume: 0.15, decay: 0.008, highPass: 1500)
            t.normalize(0.4)
        case .turning:
            t = Tape(0.42)
            t.tone(0, 0.16, f0: 660, f1: 640, volume: 0.18, decay: 0.12, buzz: 0.25)
            t.tone(0.19, 0.22, f0: 520, f1: 480, volume: 0.18, decay: 0.15, buzz: 0.25)
            t.normalize(0.3)
        case .plusOne:
            t = Tape(0.14)
            t.tone(0, 0.13, f0: 1320, f1: 1400, volume: 0.2, decay: 0.05)
            t.normalize(0.28)
        case .plusTwo:
            t = Tape(0.22)
            t.tone(0, 0.1, f0: 1320, f1: 1320, volume: 0.2, decay: 0.04)
            t.tone(0.07, 0.14, f0: 1760, f1: 1760, volume: 0.2, decay: 0.05)
            t.normalize(0.3)
        case .plusThree:
            t = Tape(0.32)
            for (k, f) in [1320.0, 1760, 2217].enumerated() {
                t.tone(Double(k) * 0.065, 0.16, f0: f, f1: f, volume: 0.2, decay: 0.05)
            }
            t.normalize(0.32)
        case .minus:
            t = Tape(0.22)
            t.tone(0, 0.2, f0: 240, f1: 150, volume: 0.25, decay: 0.09, buzz: 0.7)
            t.normalize(0.3)
        }
        return t
    }

    /// Steps of the major scale, in semitones: "Joooom" climbs it an "o" at a time.
    private static let scaleSteps = [0, 2, 4, 5, 7, 9, 11, 12, 14, 16, 17, 19, 21]

    fileprivate static func jomNote(_ step: Int) -> Tape {
        let f = 392 * pow(2, Double(scaleSteps[max(0, min(scaleSteps.count - 1, step))]) / 12)
        var t = Tape(0.12)
        t.tone(0, 0.11, f0: f * 0.97, f1: f * 1.02, volume: 0.2, decay: 0.05, buzz: 0.15)
        t.normalize(0.22)
        return t
    }

    /// An electric buzz that climbs, like the storm charging up.
    fileprivate static func chargeNote(_ step: Int) -> Tape {
        let f = 196 * pow(2, Double(scaleSteps[max(0, min(scaleSteps.count - 1, step))]) / 12)
        var t = Tape(0.12)
        t.tone(0, 0.1, f0: f, f1: f * 1.06, volume: 0.18, decay: 0.06, buzz: 0.8, wobble: 0.08, wobbleRate: 45)
        t.noise(0, 0.05, volume: 0.06, decay: 0.015, highPass: 4000)
        t.normalize(0.2)
        return t
    }
}

/// A strip of samples that a sound is drawn into, layer by layer. Times and lengths are in seconds.
fileprivate struct Tape {
    static let rate = 44100.0
    var s: [Float]

    init(_ seconds: Double) { s = [Float](repeating: 0, count: Int(seconds * Self.rate)) }

    /// A tone gliding from f0 to f1 Hz. It starts within a few milliseconds and fades out by its end; with `decay`
    /// it also dies away (to about a third every `decay` seconds). `buzz` mixes in a square wave, `wobble` a vibrato.
    mutating func tone(_ start: Double, _ length: Double, f0: Double, f1: Double, volume: Double, decay: Double? = nil,
                       buzz: Double = 0, wobble: Double = 0, wobbleRate: Double = 6) {
        let a = Int(start * Self.rate), n = Int(length * Self.rate)
        var phase = 0.0
        for i in 0..<n {
            let k = a + i
            guard k < s.count else { break }
            let t = Double(i) / Self.rate
            var f = f0 * pow(f1 / f0, Double(i) / Double(max(1, n)))
            if wobble > 0 { f *= 1 + wobble * sin(2 * .pi * wobbleRate * t) }
            phase += 2 * .pi * f / Self.rate
            let sine = sin(phase)
            let v = sine * (1 - buzz) + (sine >= 0 ? 0.7 : -0.7) * buzz
            var env = min(1, t / 0.004) * min(1, (length - t) / 0.015)
            if let decay { env *= exp(-t / decay) }
            s[k] += Float(v * env * volume)
        }
    }

    /// A burst of noise: muffled by `lowPass` (a rumble) or made crisp by `highPass` (a click). Its loudest
    /// moment is `volume`, whatever the filter. `wobble` makes it roll, louder and softer `wobbleRate` times a second.
    mutating func noise(_ start: Double, _ length: Double, volume: Double, decay: Double, lowPass: Double? = nil,
                        highPass: Double? = nil, attack: Double = 0.002, wobble: Double = 0, wobbleRate: Double = 0) {
        let a = Int(start * Self.rate), n = Int(length * Self.rate)
        guard n > 0 else { return }
        var raw = [Double](repeating: 0, count: n)
        var lp1 = 0.0, lp2 = 0.0, slow = 0.0
        let al = lowPass.map { 1 - exp(-2 * .pi * $0 / Self.rate) } ?? 1
        let ah = highPass.map { 1 - exp(-2 * .pi * $0 / Self.rate) } ?? 0
        for i in 0..<n {
            var x = Double.random(in: -1...1)
            if highPass != nil {
                slow += ah * (x - slow)
                x -= slow
            }
            if lowPass != nil {
                lp1 += al * (x - lp1)
                lp2 += al * (lp1 - lp2)
                x = lp2
            }
            raw[i] = x
        }
        let peak = raw.reduce(0) { max($0, abs($1)) }
        guard peak > 0 else { return }
        for i in 0..<n {
            let k = a + i
            guard k < s.count else { break }
            let t = Double(i) / Self.rate
            var env = min(1, t / max(0.0005, attack)) * min(1, (length - t) / 0.01) * exp(-t / decay)
            if wobble > 0 { env *= 1 - wobble + wobble * (0.5 + 0.5 * sin(2 * .pi * wobbleRate * t)) }
            s[k] += Float(raw[i] / peak * env * volume)
        }
    }

    /// Scales the whole strip so its loudest moment is `peak`, which keeps every sound gentle.
    mutating func normalize(_ peak: Float) {
        let m = s.reduce(Float(0)) { max($0, abs($1)) }
        guard m > 0 else { return }
        let k = peak / m
        for i in s.indices { s[i] *= k }
    }
}

/// Lowers the music while the announcer speaks, so "Go!" and "Clean!" are heard over it.
private final class AnnouncerDuck: NSObject, AVSpeechSynthesizerDelegate {
    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didStart utterance: AVSpeechUtterance) { duck(true) }
    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        duck(synthesizer.isSpeaking)
    }
    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        duck(synthesizer.isSpeaking)
    }

    private func duck(_ on: Bool) { DispatchQueue.main.async { Music.shared.duckForVoice(on) } }
}
