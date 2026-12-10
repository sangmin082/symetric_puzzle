import GoogleMobileAds
import SwiftUI

/// 힌트 앞에 보여 주는 광고 (AdMob).
/// 전면 광고 단위가 있으면 전면 광고를, 없으면 보상형 광고를 쓴다.
/// 광고가 준비되지 않았으면 기다리게 하지 않고 힌트를 그냥 준다.
@MainActor
final class Ads: NSObject, ObservableObject {
    static let shared = Ads()

    private enum Unit {
        #if DEBUG
        // 구글이 주는 시험용 광고 단위 — 개발 중 실제 광고를 누르지 않도록
        static let interstitial = "ca-app-pub-3940256099942544/4411468910"
        static let rewarded = "ca-app-pub-3940256099942544/1712485313"
        #else
        /// 전면 광고 단위 ID. 비어 있으면 보상형 광고를 대신 쓴다.
        static let interstitial = "ca-app-pub-1063542820867439/7147994018"
        static let rewarded = "ca-app-pub-1063542820867439/3859485693"
        #endif
    }

    /// UI 테스트·스크린샷에서는 `-disableAds YES`로 끈다.
    let isDisabled = UserDefaults.standard.bool(forKey: "disableAds")

    private var interstitial: InterstitialAd?
    private var rewarded: RewardedAd?
    private var isLoading = false
    private var started = false
    private var earned = false
    private var completion: ((Bool) -> Void)?

    /// 지금 힌트 앞에 광고를 보여야 하는가
    var isActive: Bool { !isDisabled && !Store.shared.adsRemoved }

    func start() {
        guard isActive, !started else { return }
        started = true
        MobileAds.shared.start { [weak self] _ in
            Task { @MainActor in self?.load() }
        }
    }

    private func load() {
        guard isActive, started, !isLoading, interstitial == nil, rewarded == nil else { return }
        isLoading = true
        Task {
            defer { isLoading = false }
            do {
                if Unit.interstitial.isEmpty {
                    let ad = try await RewardedAd.load(with: Unit.rewarded, request: Request())
                    ad.fullScreenContentDelegate = self
                    rewarded = ad
                } else {
                    let ad = try await InterstitialAd.load(with: Unit.interstitial, request: Request())
                    ad.fullScreenContentDelegate = self
                    interstitial = ad
                }
            } catch {
                // 광고가 없으면 힌트는 광고 없이 준다. 다음에 다시 받아 본다.
            }
        }
    }

    /// 광고를 보여 주고, 끝나면 힌트를 줘도 되는지 알려 준다.
    func show(completion: @escaping (Bool) -> Void) {
        guard isActive, self.completion == nil else {
            completion(true)
            return
        }
        if let ad = interstitial {
            interstitial = nil
            self.completion = completion
            earned = true
            ad.present(from: nil)
        } else if let ad = rewarded {
            rewarded = nil
            self.completion = completion
            earned = false
            ad.present(from: nil) { [weak self] in
                Task { @MainActor in self?.earned = true }
            }
        } else {
            start()
            load()
            completion(true)
        }
    }

    private func finish(granted: Bool) {
        let done = completion
        completion = nil
        load()
        done?(granted)
    }
}

extension Ads: FullScreenContentDelegate {
    nonisolated func adDidDismissFullScreenContent(_ ad: FullScreenPresentingAd) {
        Task { @MainActor in
            // 보상 알림이 닫힘 알림보다 늦게 오는 경우를 위해 한 박자 기다린다
            try? await Task.sleep(nanoseconds: 150_000_000)
            finish(granted: earned)
        }
    }

    nonisolated func ad(_ ad: FullScreenPresentingAd, didFailToPresentFullScreenContentWithError error: Error) {
        Task { @MainActor in finish(granted: true) }
    }
}
