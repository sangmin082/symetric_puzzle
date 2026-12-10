import SwiftUI

@main
struct SymmetryPuzzleApp: App {
    @StateObject private var store = ProgressStore()
    @ObservedObject private var gameCenter = GameCenter.shared

    var body: some Scene {
        WindowGroup {
            HomeView()
                .environmentObject(store)
                .preferredColorScheme(.light)
                .onAppear {
                    gameCenter.start()
                    Store.shared.start()
                    Ads.shared.start()
                }
                .onChange(of: gameCenter.isAuthenticated) {
                    if gameCenter.isAuthenticated { store.submitBestScores() }
                }
        }
    }
}
