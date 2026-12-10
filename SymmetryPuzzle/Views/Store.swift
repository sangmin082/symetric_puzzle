import StoreKit
import SwiftUI

/// 인앱 결제 — '광고 제거' 하나 (한 번 사면 계속 유지되는 비소모성 상품)
@MainActor
final class Store: ObservableObject {
    static let shared = Store()
    static let removeAdsID = "com.symmetrypuzzle.game.removeads"
    private static let cacheKey = "store.adsRemoved"

    @Published private(set) var adsRemoved = UserDefaults.standard.bool(forKey: cacheKey)
    @Published private(set) var product: Product?
    @Published private(set) var isBusy = false
    @Published var failed = false

    private var updates: Task<Void, Never>?

    func start() {
        guard updates == nil else { return }
        updates = Task { [weak self] in
            for await update in Transaction.updates {
                if case .verified(let transaction) = update { await transaction.finish() }
                await self?.refresh()
            }
        }
        Task {
            await refresh()
            await loadProduct()
        }
    }

    func loadProduct() async {
        guard product == nil else { return }
        product = try? await Product.products(for: [Self.removeAdsID]).first
    }

    func purchase() async {
        guard let product, !isBusy else { return }
        isBusy = true
        defer { isBusy = false }
        do {
            if case .success(.verified(let transaction)) = try await product.purchase() {
                await transaction.finish()
                setRemoved(true)
            }
        } catch {
            failed = true
        }
    }

    func restore() async {
        guard !isBusy else { return }
        isBusy = true
        defer { isBusy = false }
        do {
            try await AppStore.sync()
            await refresh()
        } catch {
            // 사용자가 로그인 창을 닫은 경우 등 — 조용히 넘어간다
        }
    }

    private func refresh() async {
        var owned = false
        for await entitlement in Transaction.currentEntitlements {
            if case .verified(let transaction) = entitlement,
               transaction.productID == Self.removeAdsID, transaction.revocationDate == nil {
                owned = true
            }
        }
        setRemoved(owned)
    }

    private func setRemoved(_ value: Bool) {
        guard adsRemoved != value else { return }
        adsRemoved = value
        UserDefaults.standard.set(value, forKey: Self.cacheKey)
    }
}

/// '광고 제거' 구매 화면
struct RemoveAdsView: View {
    @ObservedObject private var shop = Store.shared
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            VStack(spacing: 18) {
                Image(systemName: "lightbulb.fill")
                    .font(.system(size: 44))
                    .foregroundStyle(Theme.gold)
                    .padding(.top, 28)
                Text("광고 제거")
                    .font(.system(.title, design: .rounded, weight: .heavy))
                    .foregroundStyle(Theme.text)
                Text("한 번 구매하면 광고 없이 힌트를 바로 볼 수 있습니다.")
                    .font(.callout)
                    .foregroundStyle(Theme.textSoft)
                    .multilineTextAlignment(.center)

                Spacer(minLength: 8)

                if shop.adsRemoved {
                    Label("광고가 제거되었습니다", systemImage: "checkmark.circle.fill")
                        .font(.headline)
                        .foregroundStyle(Theme.gold)
                        .accessibilityIdentifier("adsRemoved")
                } else {
                    Button {
                        Task { await shop.purchase() }
                    } label: {
                        if let product = shop.product {
                            Text("광고 제거") + Text(verbatim: " · \(product.displayPrice)")
                        } else {
                            Text("상품 정보를 불러오는 중…")
                        }
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(shop.product == nil || shop.isBusy)
                    .accessibilityIdentifier("buyRemoveAds")

                    Button("구매 복원") { Task { await shop.restore() } }
                        .buttonStyle(PrimaryButtonStyle(filled: false))
                        .disabled(shop.isBusy)
                }
                Button("닫기") { dismiss() }
                    .font(.subheadline)
                    .foregroundStyle(Theme.textSoft)
                    .padding(.vertical, 8)
            }
            .padding(.horizontal, 28)
            .padding(.bottom, 12)
        }
        .presentationDetents([.medium])
        .preferredColorScheme(.dark)
        .task { await shop.loadProduct() }
        .alert("구매를 마치지 못했습니다", isPresented: $shop.failed) {
            Button("확인", role: .cancel) {}
        } message: {
            Text("잠시 뒤 다시 시도해 주세요.")
        }
    }
}
