import SwiftUI

@main
struct SymmetryPuzzleApp: App {
    @StateObject private var store = ProgressStore()

    var body: some Scene {
        WindowGroup {
            HomeView()
                .environmentObject(store)
                .preferredColorScheme(.dark)
        }
    }
}
