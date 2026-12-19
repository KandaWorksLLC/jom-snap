import AVFoundation
import Darwin
import Foundation
import MachO
import MetricKit
import UIKit

/// The game's own log, kept in Documents/Logs so it shows up in the Files app (also inside LiveContainer, where
/// a crash is filed under LiveContainer and iOS's own report is hard to find) and can be shared from Settings.
/// Kelvin asked for it on 2026-12-10, after 1.10.0 closed by itself while he turned and folded his iPhone Duo.
///
/// It notes rare events only: launches, screens connecting and changing size, rotations and folds, the camera,
/// audio hardware changes, game steps, heat and memory warnings. Nothing per frame, and no player names or
/// pictures. Every line carries the app's memory use, so being shut down for using too much memory shows up as
/// a climb. If the app crashes, the log also gets why: Swift's own error message (the Swift runtime writes it to
/// stderr, which points at this log), an uncaught exception with its reason, or the signal, with a backtrace.
enum Diagnostics {
    static let folder: URL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("Logs", isDirectory: true)
    static let logURL = folder.appendingPathComponent("JomSnap-log.txt")
    static let olderLogURL = folder.appendingPathComponent("JomSnap-log-older.txt")
    /// Left by the crash handler; the next launch turns it into `lastCrash` and removes it.
    fileprivate static let crashMarkURL = folder.appendingPathComponent("crashed")
    /// There while the game is on screen and active, gone once it isn't or is closing. Still there at the next
    /// launch (with no crash mark) means iOS ended the game while it was being played, without a crash the
    /// handlers could catch: too much memory, or a freeze its watchdog stopped.
    private static let onScreenMarkURL = folder.appendingPathComponent("on-screen")
    private static let lastCrashKey = "JomSnap.lastCrash"

    private static let lock = NSLock()
    private static var fd: Int32 = -1
    private static var started = false
    private static var observers: [NSObjectProtocol] = []
    private static let metrics = MetricsListener()
    private static let clock: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd HH:mm:ss.SSS"
        return f
    }()

    /// When the game last crashed, for Settings.
    static var lastCrash: Date? {
        get { UserDefaults.standard.object(forKey: lastCrashKey) as? Date }
        set { UserDefaults.standard.set(newValue, forKey: lastCrashKey) }
    }

    static var lastCrashText: String {
        lastCrash.map { $0.formatted(date: .abbreviated, time: .shortened) } ?? "None"
    }

    /// Everything worth sending: the log, the older log and any reports iOS handed over.
    static var files: [URL] {
        let all = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        let marks = [crashMarkURL.lastPathComponent, onScreenMarkURL.lastPathComponent]
        return all.filter { !marks.contains($0.lastPathComponent) }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    // MARK: - Start

    /// Called first thing at launch.
    static func start() {
        guard !started else { return }
        started = true
        let fm = FileManager.default
        try? fm.createDirectory(at: folder, withIntermediateDirectories: true)
        let crashedLastTime = fm.fileExists(atPath: crashMarkURL.path)
        if crashedLastTime {
            lastCrash = (try? fm.attributesOfItem(atPath: crashMarkURL.path))?[.modificationDate] as? Date ?? Date()
            try? fm.removeItem(at: crashMarkURL)
        }
        let endedSuddenly = !crashedLastTime && fm.fileExists(atPath: onScreenMarkURL.path)
        if endedSuddenly {
            // About when it ended: the log's last line.
            lastCrash = (try? fm.attributesOfItem(atPath: logURL.path))?[.modificationDate] as? Date ?? Date()
        }
        try? fm.removeItem(at: onScreenMarkURL)
        // Keep it small: past 1 MB the log becomes the older log, and only one older log is kept.
        if let size = (try? fm.attributesOfItem(atPath: logURL.path))?[.size] as? Int, size > 1_000_000 {
            try? fm.removeItem(at: olderLogURL)
            try? fm.moveItem(at: logURL, to: olderLogURL)
        }
        let file = open(logURL.path, O_WRONLY | O_CREAT | O_APPEND, 0o644)
        guard file >= 0 else { return }
        lock.lock()
        fd = file
        lock.unlock()
        // Swift's error messages ("Index out of range", "Unexpectedly found nil") go to stderr right before a
        // crash. Send them to the log too.
        dup2(file, STDERR_FILENO)
        CrashCatcher.install(logFD: file, markPath: crashMarkURL.path)

        let info = Bundle.main.infoDictionary ?? [:]
        let version = "\(info["CFBundleShortVersionString"] ?? "?") (\(info["CFBundleVersion"] ?? "?"))"
        let process = ProcessInfo.processInfo.processName
        Diagnostics.log("")
        Diagnostics.log("=== Jom Snap! \(version) started. iOS \(UIDevice.current.systemVersion), \(deviceModel), "
            + "app process \(process)\(process == "JomSnap" ? "" : " (inside another app, e.g. LiveContainer)") ===")
        Diagnostics.log("Binary \(binaryUUID) at 0x\(String(UInt(bitPattern: #dsohandle), radix: 16)). To find code in a "
            + "crash: address - this + 0x100000000, then look it up in this build's symbols.")
        if crashedLastTime { Diagnostics.log("The last run crashed (see the CRASH lines above).") }
        if endedSuddenly {
            Diagnostics.log("The last run ended suddenly while the game was on screen, with no crash to catch: iOS "
                + "ends a game like that for using too much memory (see the MB numbers above) or for freezing.")
        }
        Diagnostics.log("Heat \(ProcessInfo.processInfo.thermalState.name), Low Power Mode \(ProcessInfo.processInfo.isLowPowerModeEnabled ? "on" : "off")")
        watch()
        MXMetricManager.shared.add(metrics)
    }

    // MARK: - Writing

    /// Adds one line to the log (any thread). Written straight to the file, so it survives a crash a moment later.
    static func log(_ message: String) {
        lock.lock()
        defer { lock.unlock() }
        guard fd >= 0 else { return }
        let line = "\(clock.string(from: Date())) [\(memoryMB) MB] \(message)\n"
        let bytes = Array(line.utf8)
        _ = write(fd, bytes, bytes.count)
    }

    /// Called by the uncaught-exception handler, just before the app ends.
    fileprivate static func record(_ exception: NSException) {
        var text = "\n=== CRASH: uncaught exception \(exception.name.rawValue) ===\n"
        text += "Reason: \(exception.reason ?? "none")\n"
        text += exception.callStackSymbols.joined(separator: "\n")
        text += "\n=== end of exception ===\n"
        let bytes = Array(text.utf8)
        // No lock: the exception may have been thrown while another thread was writing a line.
        if fd >= 0 { _ = write(fd, bytes, bytes.count) }
    }

    /// The app's memory use (what iOS counts when it decides to end an app for using too much).
    static var memoryMB: Int {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
            }
        }
        return result == KERN_SUCCESS ? Int(info.phys_footprint / 1_048_576) : -1
    }

    // MARK: - What gets noted

    private static func watch() {
        let nc = NotificationCenter.default
        func on(_ name: Notification.Name, _ text: @escaping (Notification) -> String?) {
            // No queue: the line is written right away, on whatever thread posted it.
            observers.append(nc.addObserver(forName: name, object: nil, queue: nil) { note in
                if let line = text(note) { Diagnostics.log(line) }
            })
        }
        on(UIApplication.didReceiveMemoryWarningNotification) { _ in "Memory warning from iOS" }
        on(UIApplication.willTerminateNotification) { _ in
            Diagnostics.onScreen(false)
            return "iOS is closing the app"
        }
        // The on-screen mark follows the phone's screen (not the TV's): set while it's active, cleared as soon as
        // it isn't (the app switcher, Control Center), so closing the game from the app switcher never counts.
        func phone(_ note: Notification) -> Bool {
            (note.object as? UIWindowScene)?.session.role == .windowApplication
        }
        on(UIScene.didActivateNotification) { note in
            if phone(note) { Diagnostics.onScreen(true) }
            return nil
        }
        on(UIScene.willDeactivateNotification) { note in
            if phone(note) { Diagnostics.onScreen(false) }
            return nil
        }
        on(ProcessInfo.thermalStateDidChangeNotification) { _ in "Heat \(ProcessInfo.processInfo.thermalState.name)" }
        UIDevice.current.beginGeneratingDeviceOrientationNotifications()
        on(UIDevice.orientationDidChangeNotification) { _ in "Phone turned: \(UIDevice.current.orientation.name)" }
        on(UIScene.willConnectNotification) { "Screen connected: \(Diagnostics.describe($0.object))" }
        on(UIScene.didDisconnectNotification) { "Screen disconnected: \(Diagnostics.describe($0.object))" }
        on(UIScene.didActivateNotification) { "Screen active: \(Diagnostics.describe($0.object))" }
        on(UIScene.willDeactivateNotification) { "Screen inactive: \(Diagnostics.describe($0.object))" }
        on(UIScene.didEnterBackgroundNotification) { "Screen in background: \(Diagnostics.describe($0.object))" }
        on(UIScene.willEnterForegroundNotification) { "Screen coming back: \(Diagnostics.describe($0.object))" }
        on(AVAudioSession.routeChangeNotification) { note in
            let raw = note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt ?? 0
            // Port types only ("Speaker", "AirPlay"): port names can hold people's names.
            let outputs = AVAudioSession.sharedInstance().currentRoute.outputs.map(\.portType.rawValue)
            return "Audio route changed (reason \(raw)): \(outputs.joined(separator: ", "))"
        }
        on(AVAudioSession.interruptionNotification) { note in
            let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt ?? 0
            return "Audio interrupted: \(raw == AVAudioSession.InterruptionType.began.rawValue ? "began" : "ended")"
        }
        on(AVAudioSession.mediaServicesWereResetNotification) { _ in "iOS reset its audio services" }
        on(.AVAudioEngineConfigurationChange) { _ in "An audio engine stopped for an audio hardware change" }
        on(AVCaptureSession.runtimeErrorNotification) { note in
            let error = note.userInfo?[AVCaptureSessionErrorKey] as? NSError
            return "Camera error \(error?.code ?? 0): \(error?.localizedDescription ?? "unknown")"
        }
        on(AVCaptureSession.wasInterruptedNotification) { note in
            "Camera interrupted (reason \(note.userInfo?[AVCaptureSessionInterruptionReasonKey] as? Int ?? -1))"
        }
        on(AVCaptureSession.interruptionEndedNotification) { _ in "Camera interruption ended" }
        on(AVCaptureDevice.wasDisconnectedNotification) { "Camera disconnected: \(Diagnostics.describe($0.object))" }
        on(AVCaptureDevice.wasConnectedNotification) { "Camera connected: \(Diagnostics.describe($0.object))" }
    }

    private static func onScreen(_ on: Bool) {
        if on {
            _ = FileManager.default.createFile(atPath: onScreenMarkURL.path, contents: nil)
        } else {
            try? FileManager.default.removeItem(at: onScreenMarkURL)
        }
    }

    /// A screen (phone or TV, size, orientation, which display) or a camera, in a few words.
    static func describe(_ object: Any?) -> String {
        if let scene = object as? UIWindowScene {
            let role = scene.session.role == .windowApplication ? "phone" : "TV"
            let size: CGSize
            if #available(iOS 26.0, *) {
                size = scene.effectiveGeometry.coordinateSpace.bounds.size
            } else {
                size = scene.coordinateSpace.bounds.size
            }
            let pixels = scene.screen.nativeBounds.size
            return "\(role) \(text(size)) \(scene.effectiveGeometry.interfaceOrientation.name), "
                + "display \(text(pixels)) px"
        }
        if let device = object as? AVCaptureDevice {
            return "\(device.deviceType.rawValue), position \(device.position.rawValue)"
        }
        return object.map { "\(type(of: $0))" } ?? "?"
    }

    /// "1194x834", without ever converting to Int (that would crash on an odd value, in a crash logger).
    static func text(_ size: CGSize) -> String {
        String(format: "%.0fx%.0f", size.width, size.height)
    }

    // MARK: - Device facts

    private static var deviceModel: String {
        var u = utsname()
        uname(&u)
        return withUnsafeBytes(of: &u.machine) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
    }

    /// Matches a crash to the exact build (the same number is in the build's symbols).
    fileprivate static var binaryUUID: String {
        let header = #dsohandle.load(as: mach_header_64.self)
        var cursor = #dsohandle + MemoryLayout<mach_header_64>.size
        for _ in 0..<header.ncmds {
            let command = cursor.load(as: load_command.self)
            if command.cmd == UInt32(LC_UUID) {
                return UUID(uuid: cursor.load(as: uuid_command.self).uuid).uuidString
            }
            cursor += Int(command.cmdsize)
        }
        return "?"
    }

    fileprivate static var fileStamp: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd-HHmmss"
        return f.string(from: Date())
    }
}

// MARK: - iOS's own reports

/// iOS hands the app its crash and hang reports (MetricKit), usually on the next launch. Saved next to the log.
/// Inside LiveContainer iOS hands over LiveContainer's reports instead (its own menu, other apps run in it), and
/// Kelvin's three reports of 2026-12-11 were all of those. So only a report with this build's code in its call
/// stacks is kept; the others just get a line in the log.
private final class MetricsListener: NSObject, MXMetricManagerSubscriber {
    func didReceive(_ payloads: [MXDiagnosticPayload]) {
        let ours = Data(Diagnostics.binaryUUID.utf8)
        for (i, payload) in payloads.enumerated() {
            let json = payload.jsonRepresentation()
            let counts = "\(payload.crashDiagnostics?.count ?? 0) crashes, \(payload.hangDiagnostics?.count ?? 0) hangs"
            guard json.range(of: ours) != nil else {
                Diagnostics.log("iOS sent a report (\(counts)) without any of Jom Snap's code in it "
                                + "(LiveContainer's own, or another app's): not kept")
                continue
            }
            let name = "ios-report-\(Diagnostics.fileStamp)-\(i).json"
            try? json.write(to: Diagnostics.folder.appendingPathComponent(name))
            Diagnostics.log("iOS sent a report (\(counts)): \(name)")
        }
    }
}

// MARK: - Crash catcher

/// Writes why the app is crashing into the log, then lets the crash carry on as normal, so iOS still makes its
/// own report. A signal handler may only make a few system calls, so everything it needs is set up beforehand
/// and it writes fixed text plus a backtrace.
private enum CrashCatcher {
    static func install(logFD: Int32, markPath: String) {
        crashLogFD = logFD
        crashMarkPath = strdup(markPath)
        let frames = UnsafeMutablePointer<UnsafeMutableRawPointer?>.allocate(capacity: crashFrameCapacity)
        frames.initialize(repeating: nil, count: crashFrameCapacity)
        crashFrames = frames
        // Looked up by name, so the build doesn't depend on which C headers the SDK exposes to Swift.
        let anyImage = UnsafeMutableRawPointer(bitPattern: -2)  // RTLD_DEFAULT
        if let f = dlsym(anyImage, "backtrace") { crashBacktrace = unsafeBitCast(f, to: BacktraceFunction.self) }
        if let f = dlsym(anyImage, "backtrace_symbols_fd") { crashSymbols = unsafeBitCast(f, to: SymbolsFunction.self) }

        // A stack of its own, so even running out of stack (endless recursion) gets logged.
        let size = 128 * 1024
        var stack = stack_t(ss_sp: UnsafeMutableRawPointer.allocate(byteCount: size, alignment: 16), ss_size: size, ss_flags: 0)
        sigaltstack(&stack, nil)

        let previous = UnsafeMutablePointer<sigaction>.allocate(capacity: crashSignalSlots)
        previous.initialize(repeating: sigaction(), count: crashSignalSlots)
        crashPrevious = previous
        for sig in [SIGABRT, SIGSEGV, SIGBUS, SIGILL, SIGTRAP, SIGFPE] where Int(sig) < crashSignalSlots {
            var action = sigaction()
            action.__sigaction_u.__sa_handler = onCrashSignal
            action.sa_flags = SA_ONSTACK
            sigaction(sig, &action, previous + Int(sig))
        }

        previousExceptionHandler = NSGetUncaughtExceptionHandler()
        NSSetUncaughtExceptionHandler { exception in
            Diagnostics.record(exception)
            markCrash()
            previousExceptionHandler?(exception)
        }
    }
}

private typealias BacktraceFunction = @convention(c) (UnsafeMutablePointer<UnsafeMutableRawPointer?>?, Int32) -> Int32
private typealias SymbolsFunction = @convention(c) (UnsafePointer<UnsafeMutableRawPointer?>?, Int32, Int32) -> Void

private let crashFrameCapacity = 128
private let crashSignalSlots = 32
private var crashLogFD: Int32 = -1
private var crashMarkPath: UnsafeMutablePointer<CChar>?
private var crashFrames: UnsafeMutablePointer<UnsafeMutableRawPointer?>?
private var crashBacktrace: BacktraceFunction?
private var crashSymbols: SymbolsFunction?
private var crashPrevious: UnsafeMutablePointer<sigaction>?
private var previousExceptionHandler: (@convention(c) (NSException) -> Void)?

/// Leaves the mark that tells the next launch the app crashed (for Settings).
private func markCrash() {
    guard let path = crashMarkPath else { return }
    let mark = open(path, O_WRONLY | O_CREAT | O_TRUNC, 0o644)
    if mark >= 0 { close(mark) }
}

private func crashWrite(_ fd: Int32, _ text: StaticString) {
    _ = write(fd, text.utf8Start, text.utf8CodeUnitCount)
}

private func signalName(_ sig: Int32) -> StaticString {
    switch sig {
    case SIGTRAP: return "SIGTRAP: a Swift safety check failed (its Fatal error line is just above)"
    case SIGABRT: return "SIGABRT: the app stopped itself (often an uncaught exception, logged just above)"
    case SIGSEGV: return "SIGSEGV: bad memory access"
    case SIGBUS: return "SIGBUS: bad memory access"
    case SIGILL: return "SIGILL: illegal instruction"
    case SIGFPE: return "SIGFPE: arithmetic error"
    default: return "a crash signal"
    }
}

/// Runs when the app crashes. Only system calls that are safe here: write, open, backtrace, sigaction.
private func onCrashSignal(_ sig: Int32) {
    let fd = crashLogFD
    if fd >= 0 {
        crashWrite(fd, "\n=== CRASH: ")
        crashWrite(fd, signalName(sig))
        crashWrite(fd, " ===\n")
        if let backtrace = crashBacktrace, let symbols = crashSymbols, let frames = crashFrames {
            let count = backtrace(frames, Int32(crashFrameCapacity))
            symbols(frames, count, fd)
        }
        crashWrite(fd, "=== end of crash ===\n")
    }
    markCrash()
    // Give the signal back to whoever had it before (normally iOS: end the app and file its report). On return
    // the failing instruction runs again and the crash happens the normal way.
    if let previous = crashPrevious, Int(sig) < crashSignalSlots {
        sigaction(sig, previous + Int(sig), nil)
    } else {
        signal(sig, SIG_DFL)
    }
}

// MARK: - Names for the log

extension ProcessInfo.ThermalState {
    var name: String {
        switch self {
        case .nominal: return "normal"
        case .fair: return "warm"
        case .serious: return "hot"
        case .critical: return "very hot"
        @unknown default: return "unknown"
        }
    }
}

extension UIDeviceOrientation {
    var name: String {
        switch self {
        case .portrait: return "upright"
        case .portraitUpsideDown: return "upside down"
        case .landscapeLeft: return "landscape (left)"
        case .landscapeRight: return "landscape (right)"
        case .faceUp: return "face up"
        case .faceDown: return "face down"
        case .unknown: return "unknown"
        @unknown default: return "other"
        }
    }
}

extension UIInterfaceOrientation {
    var name: String {
        switch self {
        case .portrait: return "portrait"
        case .portraitUpsideDown: return "portrait upside down"
        case .landscapeLeft: return "landscape left"
        case .landscapeRight: return "landscape right"
        case .unknown: return "unknown"
        @unknown default: return "other"
        }
    }
}

extension UIInterfaceOrientationMask {
    var name: String {
        if self == .all { return "all" }
        if self == .allButUpsideDown { return "all but upside down" }
        if self == .landscape { return "landscape" }
        if self == .portrait { return "portrait" }
        return "mask \(rawValue)"
    }
}
