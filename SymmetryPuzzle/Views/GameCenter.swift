import GameKit
import SwiftUI

/// Game Center 로그인, 점수 올리기, 순위표 보여 주기.
/// 로그인하지 않아도 게임은 그대로 되고, 기록은 기기에 남았다가 로그인하면 올라간다.
@MainActor
final class GameCenter: NSObject, ObservableObject {
    static let shared = GameCenter()

    @Published private(set) var isAuthenticated = false
    /// 순위표를 열 수 없을 때 띄울 안내
    @Published var showSignInHelp = false

    /// Game Center가 건네준 로그인 화면 (순위표를 열려고 할 때만 띄운다 — 실행하자마자 끼어들지 않게)
    private var signInController: UIViewController?
    /// UI 테스트용 실행 인자: -disableGameCenter YES
    private let isDisabled = UserDefaults.standard.bool(forKey: "disableGameCenter")

    func start() {
        guard !isDisabled, GKLocalPlayer.local.authenticateHandler == nil else { return }
        GKLocalPlayer.local.authenticateHandler = { [weak self] controller, _ in
            Task { @MainActor in
                guard let self else { return }
                self.signInController = controller
                self.isAuthenticated = GKLocalPlayer.local.isAuthenticated
            }
        }
    }

    /// 점수를 올린다. 순위표가 '가장 좋은 점수'만 남기므로 매번 올려도 된다.
    func submit(_ score: Int, to leaderboardID: String) {
        guard isAuthenticated else { return }
        GKLeaderboard.submitScore(score, context: 0, player: GKLocalPlayer.local,
                                  leaderboardIDs: [leaderboardID]) { _ in }
    }

    /// 순위표를 연다. id가 없으면 전체 순위표 목록.
    func showLeaderboard(_ leaderboardID: String? = nil) {
        guard !isDisabled, let root = topController else {
            showSignInHelp = true
            return
        }
        if isAuthenticated {
            let controller = leaderboardID.map {
                GKGameCenterViewController(leaderboardID: $0, playerScope: .global, timeScope: .allTime)
            } ?? GKGameCenterViewController(state: .leaderboards)
            controller.gameCenterDelegate = self
            root.present(controller, animated: true)
        } else if let signInController, signInController.presentingViewController == nil {
            root.present(signInController, animated: true)
        } else {
            showSignInHelp = true
        }
    }

    private var topController: UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let scene = scenes.first { $0.activationState == .foregroundActive } ?? scenes.first
        var top = scene?.keyWindow?.rootViewController
        while let presented = top?.presentedViewController { top = presented }
        return top
    }
}

extension GameCenter: GKGameCenterControllerDelegate {
    nonisolated func gameCenterViewControllerDidFinish(_ gameCenterViewController: GKGameCenterViewController) {
        Task { @MainActor in
            gameCenterViewController.dismiss(animated: true)
        }
    }
}

/// 순위표 버튼이 있는 화면에 붙이는 안내 알림
struct GameCenterHelp: ViewModifier {
    @ObservedObject private var gameCenter = GameCenter.shared

    func body(content: Content) -> some View {
        content.alert("Game Center에 로그인해 주세요", isPresented: $gameCenter.showSignInHelp) {
            Button("확인", role: .cancel) {}
        } message: {
            Text("설정 앱 › Game Center에서 로그인하면 기록이 순위표에 올라갑니다.")
        }
    }
}

extension View {
    func gameCenterHelp() -> some View { modifier(GameCenterHelp()) }
}
