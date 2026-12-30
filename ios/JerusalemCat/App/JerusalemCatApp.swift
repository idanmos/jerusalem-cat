import SwiftUI

@main
struct JerusalemCatApp: App {
    var body: some Scene {
        #if os(macOS)
        Window("Jerusalem Cat", id: "game") { GameView().frame(minWidth: 640, minHeight: 440) } // the only one: closing it ends the game
            .defaultSize(width: 1280, height: 800)
            .windowStyle(.hiddenTitleBar)
        #else
        WindowGroup { GameView() }
        #endif
    }
}
