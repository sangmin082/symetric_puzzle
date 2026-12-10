import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var store: ProgressStore
    @ObservedObject private var shop = Store.shared
    @State private var showHowTo = false
    @State private var showStore = false

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.background.ignoresSafeArea()

                VStack(spacing: 0) {
                    Spacer(minLength: 16)
                    wordmark
                    Spacer(minLength: 16)
                    summary
                        .padding(.bottom, 6)
                    menu
                    HStack(spacing: 20) {
                        Button {
                            showHowTo = true
                        } label: {
                            Label("놀이 방법", systemImage: "questionmark.circle")
                        }
                        Button {
                            GameCenter.shared.showLeaderboard()
                        } label: {
                            Label("순위표", systemImage: "trophy")
                        }
                        .accessibilityIdentifier("leaderboards")
                        if !shop.adsRemoved {
                            Button {
                                showStore = true
                            } label: {
                                Label("광고 제거", systemImage: "nosign")
                            }
                            .accessibilityIdentifier("removeAds")
                        }
                    }
                    .labelStyle(.titleOnly)
                    .font(.footnote)
                    .foregroundStyle(Theme.textSoft)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 16)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 8)
            }
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showHowTo) { HowToPlayView() }
            .sheet(isPresented: $showStore) { RemoveAdsView() }
            .gameCenterHelp()
        }
        .tint(Theme.text)
    }

    // MARK: - 워드마크

    private var wordmark: some View {
        VStack(alignment: .leading, spacing: 22) {
            // 두 조각이 맞물려 대칭을 이룬 모양
            FigureView(parts: [
                .init(color: 0, cells: [Cell(0, 0), Cell(1, 0), Cell(0, 1), Cell(0, 2), Cell(1, 2)]),
                .init(color: 1, cells: [Cell(2, 0), Cell(3, 0), Cell(3, 1), Cell(3, 2), Cell(2, 2)]),
                .init(color: 2, cells: [Cell(1, 1), Cell(2, 1)]),
            ], cellSize: 26, symmetry: .vertical)

            VStack(alignment: .leading, spacing: 6) {
                Text("대칭 퍼즐")
                    .font(.system(size: 38, weight: .bold))
                    .tracking(-0.5)
                    .foregroundStyle(Theme.text)
                    .minimumScaleFactor(0.7)
                    .lineLimit(1)
                Text("조각을 맞춰 대칭을 완성하세요")
                    .font(.system(.callout))
                    .foregroundStyle(Theme.textSoft)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - 진행 요약

    private var summary: some View {
        HStack(spacing: 0) {
            summaryItem(value: "\(store.progress.solvedCount)", unit: "/ \(LevelStore.count)", caption: "푼 문제")
            summaryItem(value: "\(store.progress.totalStars)", unit: "★", caption: "모은 별")
            summaryItem(value: "\(store.survivalBest)", unit: "", caption: "서바이벌 최고")
        }
        .padding(.vertical, 14)
        .overlay(alignment: .top) { Rectangle().fill(Theme.hairline).frame(height: 1) }
    }

    private func summaryItem(value: String, unit: String, caption: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(caption)
                .font(.caption)
                .foregroundStyle(Theme.textSoft)
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(verbatim: value)
                    .font(.system(.title3, weight: .semibold).monospacedDigit())
                    .foregroundStyle(Theme.text)
                Text(verbatim: unit)
                    .font(.system(.caption))
                    .foregroundStyle(Theme.textSoft)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    // MARK: - 메뉴

    private var menu: some View {
        VStack(spacing: 0) {
            if let next = store.progress.nextLevel {
                NavigationLink {
                    GameScreen(levelIndex: next)
                } label: {
                    HStack {
                        if store.progress.solvedCount == 0 {
                            Text("시작하기")
                        } else {
                            Text("이어하기")
                        }
                        Spacer()
                        Text("문제 \(next + 1)")
                            .font(.system(.subheadline).monospacedDigit())
                            .opacity(0.65)
                    }
                }
                .buttonStyle(PrimaryButtonStyle())
                .accessibilityIdentifier("continue")
                .padding(.bottom, 8)
            }

            NavigationLink {
                ChapterListView()
            } label: {
                menuLabel("단계 선택", detail: "12단계 · 1,200문제")
            }
            NavigationLink {
                TimeAttackListView()
            } label: {
                menuLabel("타임어택", detail: "열 문제 기록 도전 · 순위표")
            }
            NavigationLink {
                SurvivalScreen()
            } label: {
                menuLabel("서바이벌", detail: "시간 안에 풀지 못하면 탈락")
            }
        }
        .buttonStyle(.plain)
    }

    private func menuLabel(_ title: LocalizedStringKey, detail: LocalizedStringKey) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(.system(.body, weight: .semibold))
                .foregroundStyle(Theme.text)
            Spacer()
            Text(detail)
                .font(.footnote)
                .foregroundStyle(Theme.textSoft)
            Image(systemName: "chevron.right")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Theme.text.opacity(0.3))
        }
        .padding(.vertical, 16)
        .contentShape(Rectangle())
        .modifier(RowDivider())
    }
}
