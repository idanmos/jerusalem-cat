import SwiftUI

#if os(tvOS)
import GameController

/// On a television the remote and the controllers belong to the game while the cat runs, and to the system on the map, so that Back leaves the game there.
/// Only a GCEventViewController at the root can say so, and SwiftUI's own App has none.
@main
final class JerusalemCatApp: UIResponder, UIApplicationDelegate {
    func application(_ application: UIApplication, configurationForConnecting session: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let scene = UISceneConfiguration(name: nil, sessionRole: session.role)
        scene.delegateClass = Television.self
        return scene
    }
}

final class Television: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?
    private static let root = GCEventViewController()
    /// true: the system moves the focus and Back leaves. false: every press comes to PadAndKeys
    static func bySystem(_ on: Bool) { root.controllerUserInteractionEnabled = on }

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options: UIScene.ConnectionOptions) {
        guard let scene = scene as? UIWindowScene else { return }
        let root = Television.root, game = UIHostingController(rootView: GameView())
        root.addChild(game)
        game.view.frame = root.view.bounds
        game.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        root.view.addSubview(game.view)
        game.didMove(toParent: root)
        window = UIWindow(windowScene: scene)
        window?.rootViewController = root
        window?.makeKeyAndVisible()
    }
}
#else
@main
struct JerusalemCatApp: App {
    var body: some Scene {
        #if os(macOS)
        Window("Jerusalem Cat", id: "game") { GameView().frame(minWidth: 640, minHeight: 440) } // the only one: closing it ends the game
            .defaultSize(width: 1280, height: 800)
            .windowStyle(.hiddenTitleBar)
        #elseif targetEnvironment(simulator)
        WindowGroup { GameView().inRoom() }
        #else
        WindowGroup { GameView() }
        #endif
    }
}
#endif
