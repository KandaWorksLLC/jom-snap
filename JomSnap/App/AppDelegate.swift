import UIKit
import SwiftUI

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        // First, so everything after it (and any crash) lands in the game's own log.
        Diagnostics.start()
        return true
    }

    func application(_ application: UIApplication, configurationForConnecting connectingSceneSession: UISceneSession,
                     options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        // Only the phone's own screen gets the phone UI. Anything else is the TV: on iOS 27 that scene comes from
        // the scene accessory, and a second phone UI there would start the game engine twice.
        if connectingSceneSession.role != .windowApplication {
            let config = UISceneConfiguration(name: "TV", sessionRole: connectingSceneSession.role)
            config.delegateClass = ExternalSceneDelegate.self
            return config
        }
        let config = UISceneConfiguration(name: "Phone", sessionRole: connectingSceneSession.role)
        config.delegateClass = SceneDelegate.self
        return config
    }

    func application(_ application: UIApplication, supportedInterfaceOrientationsFor window: UIWindow?) -> UIInterfaceOrientationMask {
        OrientationLock.mask
    }
}

/// TV mode is always landscape. Tabletop mode (the game on the phone's own screen, e.g. iPhone Duo's front
/// screen with the back cameras) can also be played upright, following the setting.
enum OrientationLock {
    static var mask: UIInterfaceOrientationMask {
        let s = GameEngine.shared.settings
        guard s.tabletop else { return .landscape }
        switch s.tabletopOrientation {
        case .auto: return .allButUpsideDown
        case .portrait: return .portrait
        case .landscape: return .landscape
        }
    }

    /// Re-applies the mask after tabletop mode or the setting changes, rotating the screen if needed.
    static func refresh() {
        let mask = self.mask
        Diagnostics.log("Allowed screen orientations: \(mask.name)")
        for scene in UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene })
            where scene.session.role == .windowApplication {
            scene.windows.first?.rootViewController?.setNeedsUpdateOfSupportedInterfaceOrientations()
            if mask != .allButUpsideDown {
                scene.requestGeometryUpdate(.iOS(interfaceOrientations: mask)) { _ in }
            }
        }
    }
}

class FullScreenHostingController<Content: View>: UIHostingController<Content> {
    override var prefersStatusBarHidden: Bool { true }
    override var prefersHomeIndicatorAutoHidden: Bool { true }
    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { OrientationLock.mask }
}

/// The phone's main screen. It also offers the TV its own screen, the way NX2Apple does it.
/// From iOS 27, iOS only gives an app a separate TV scene when a view controller registers it as a scene
/// accessory; the Info.plist entry alone no longer does it, and iOS just mirrors the phone (the TV then shows the
/// iPhone Duo's screen shape). iOS 26 and earlier still go by the Info.plist entry, so the app keeps both.
final class PhoneHostingController: FullScreenHostingController<PhoneRootView> {
    /// The TV registration (a UISceneAccessoryRegistration on iOS 27). Held here, because the TV screen only
    /// stays offered while the registration is alive.
    private var tvRegistration: AnyObject?

    override func viewDidLoad() {
        super.viewDidLoad()
        if #available(iOS 27.0, *) {
            let config = UISceneConfiguration(name: "TV", sessionRole: .windowExternalDisplayNonInteractive)
            config.delegateClass = ExternalSceneDelegate.self
            #if SDK_BEFORE_IOS27
            tvRegistration = registerByName(config)
            #else
            tvRegistration = registerSceneAccessory(UISceneAccessory.externalNonInteractive(sceneConfiguration: config))
            #endif
            NSLog("JomSnap TV: TV screen registered as a scene accessory: %@", tvRegistration == nil ? "no" : "yes")
            Diagnostics.log("TV screen offered to iOS (scene accessory): \(tvRegistration == nil ? "no" : "yes")")
        }
    }

    /// The game shares the phone's screen with another app (multitasking, e.g. split view on the iPhone Duo's
    /// inner screen).
    private var sharingScreen = false

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        updateTVOffer()
    }

    /// While the game shares the screen with another app, the TV mirrors the phone's whole screen (both halves)
    /// and the game plays in its own half, the way NX2Apple's games do it (Kelvin, 2026-12-11). Before, the TV
    /// kept showing only the game and the game's half of the phone stayed black. Full screen again, the TV gets
    /// its own game screen back. Turning off the registration (not dropping it) keeps the TV offer ready.
    private func updateTVOffer() {
        guard let window = view.window, let scene = window.windowScene else { return }
        // In the background iOS lays the game out at other sizes to take its app-switcher pictures (the folded
        // screen's size while the Duo is open), which looked like sharing the screen (Kelvin's 1.13 log).
        guard scene.activationState != .background else { return }
        let screen = scene.screen.bounds.size, win = window.bounds.size
        // Long side against long side and short against short, so a rotation in progress doesn't count.
        let shared = max(win.width, win.height) < max(screen.width, screen.height) - 2
            || min(win.width, win.height) < min(screen.width, screen.height) - 2
        guard shared != sharingScreen else { return }
        sharingScreen = shared
        Diagnostics.log(shared ? "Sharing the screen with another app (\(Diagnostics.text(win))): the TV mirrors the phone"
                               : "Full screen again: the TV gets its own screen")
        setTVOffered(!shared)
    }

    private func setTVOffered(_ on: Bool) {
        guard #available(iOS 27.0, *), let registration = tvRegistration else { return }
        #if SDK_BEFORE_IOS27
        // The same switch by name (see registerByName): the registration's `enabled` property.
        if let object = registration as? NSObject, object.responds(to: NSSelectorFromString("setEnabled:")) {
            object.setValue(on, forKey: "enabled")
        }
        #else
        (registration as? UISceneAccessoryRegistration)?.isEnabled = on
        #endif
    }

    /// Turning the phone and folding or opening the iPhone Duo both arrive here as a new screen size.
    override func viewWillTransition(to size: CGSize, with coordinator: UIViewControllerTransitionCoordinator) {
        super.viewWillTransition(to: size, with: coordinator)
        Diagnostics.log("Phone screen resizing to \(Diagnostics.text(size))")
        coordinator.animate(alongsideTransition: nil) { [weak self] _ in
            Diagnostics.log("Phone screen now \(Diagnostics.describe(self?.view.window?.windowScene))")
        }
    }

    #if SDK_BEFORE_IOS27
    /// The same iOS 27 call, made by name, for builds with Xcode 26 (no iOS 27 SDK): the simulator screenshot
    /// job, or an IPA built on macos-26 when GitHub's Xcode 27 machines aren't picking up jobs.
    private func registerByName(_ config: UISceneConfiguration) -> AnyObject? {
        guard let found = NSClassFromString("UISceneAccessory") else { return nil }
        let accessoryClass = found as AnyObject
        let make = NSSelectorFromString("externalNonInteractiveSceneAccessoryWithConfiguration:")
        let register = NSSelectorFromString("registerSceneAccessory:")
        guard accessoryClass.responds(to: make), responds(to: register),
              let accessory = accessoryClass.perform(make, with: config)?.takeUnretainedValue() else { return nil }
        return perform(register, with: accessory)?.takeUnretainedValue()
    }
    #endif
}

/// The phone: the game itself, or host controls while the TV shows the game.
@objc(JomSnapSceneDelegate)
final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let windowScene = scene as? UIWindowScene else { return }
        let window = UIWindow(windowScene: windowScene)
        window.rootViewController = PhoneHostingController(rootView: PhoneRootView(engine: GameEngine.shared))
        window.makeKeyAndVisible()
        self.window = window
        GameEngine.shared.boot()
    }
}

/// The TV over AirPlay Screen Mirroring: a full-screen game view of its own, at the TV's own size and shape.
/// iOS 26 and earlier create it from the Info.plist entry (UIWindowSceneSessionRoleExternalDisplayNonInteractive);
/// iOS 27 creates it from the scene accessory that PhoneHostingController registers. Either way the phone goes
/// dark while the TV plays (PhoneRootView).
@objc(JomSnapExternalSceneDelegate)
final class ExternalSceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let windowScene = scene as? UIWindowScene else { return }
        // Use the TV's best mode, and keep the picture inside the TV's overscan by shrinking the window's
        // bounds rather than resampling the whole frame (the default), which softens text.
        let screen = windowScene.screen
        if let best = screen.preferredMode ?? screen.availableModes.max(by: { $0.size.width * $0.size.height < $1.size.width * $1.size.height }),
           screen.currentMode != best {
            screen.currentMode = best
        }
        screen.overscanCompensation = .insetBounds
        NSLog("JomSnap TV: mode %@ of %@, native %@ at scale %.1f, overscan insets %@",
              NSCoder.string(for: screen.currentMode?.size ?? .zero),
              screen.availableModes.map { NSCoder.string(for: $0.size) }.joined(separator: ", "),
              NSCoder.string(for: screen.nativeBounds.size), screen.scale,
              NSCoder.string(for: screen.overscanCompensationInsets))
        let window = UIWindow(windowScene: windowScene)
        window.rootViewController = FullScreenHostingController(rootView: GameScreenView(engine: GameEngine.shared, isTV: true))
        window.isHidden = false
        self.window = window
        Diagnostics.log("TV screen ready: \(Diagnostics.text(screen.currentMode?.size ?? .zero)) px, \(Diagnostics.describe(windowScene))")
        GameEngine.shared.tvConnected = true
    }

    func sceneDidDisconnect(_ scene: UIScene) {
        Diagnostics.log("TV screen gone")
        window = nil
        GameEngine.shared.tvConnected = false
    }
}
