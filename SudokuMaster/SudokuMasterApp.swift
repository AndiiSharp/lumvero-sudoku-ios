import SwiftUI

@main
struct SudokuMasterApp: App {
    @StateObject private var game = GameViewModel()

    var body: some Scene {
        WindowGroup {
            Group {
                if let scene = ScreenshotMode.scene, ScreenshotMode.gameScenes.contains(scene) {
                    NavigationStack { GameView() }
                } else {
                    ContentView()
                }
            }
            .environmentObject(game)
            .preferredColorScheme(nil)
            .onAppear { ScreenshotMode.prepare(game) }
        }
    }
}

/// Nur für die automatisch erzeugten App-Store-Screenshots (Startargument `-shot <szene>`).
enum ScreenshotMode {
    static let scene: String? = {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-shot"), i + 1 < args.count else { return nil }
        return args[i + 1]
    }()
    static var isActive: Bool { scene != nil }
    static let gameScenes: Set<String> = ["game", "killer", "notes", "zen"]

    @MainActor
    static func prepare(_ game: GameViewModel) {
        guard let scene else { return }
        game.screenshotSetup(scene: scene)
    }
}
