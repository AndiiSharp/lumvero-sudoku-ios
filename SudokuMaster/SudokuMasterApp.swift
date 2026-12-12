import SwiftUI

@main
struct SudokuMasterApp: App {
    @StateObject private var game = GameViewModel()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(game)
                .preferredColorScheme(nil)
        }
    }
}
