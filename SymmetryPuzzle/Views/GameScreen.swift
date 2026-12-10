import SwiftUI

/// 단계 문제를 푸는 화면
struct GameScreen: View {
    @EnvironmentObject private var store: ProgressStore
    @Environment(\.dismiss) private var dismiss

    @State private var levelIndex: Int
    @State private var puzzle: Puzzle
    @State private var showWin = false
    @State private var earnedStars = 0
    @State private var askAd = false
    @State private var showStore = false

    init(levelIndex: Int) {
        let index = min(max(levelIndex, 0), LevelStore.count - 1)
        _levelIndex = State(initialValue: index)
        _puzzle = State(initialValue: Puzzle(level: LevelStore.all[index]))
    }

    private var chapter: Int { LevelStore.chapter(of: levelIndex) }
    private var numberInChapter: Int { levelIndex - chapter * LevelStore.perChapter + 1 }

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            VStack(spacing: 14) {
                header
                PlayArea(puzzle: $puzzle, isLocked: showWin, onChange: checkSolved)
                tip
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 10)

            if showWin {
                winOverlay
                    .transition(.opacity.combined(with: .scale(scale: 0.92)))
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .confirmationDialog("힌트 더 보기", isPresented: $askAd, titleVisibility: .visible) {
            Button("광고 보고 힌트 받기") { Ads.shared.show { granted in if granted { applyHint() } } }
            Button("광고 제거") { showStore = true }
            Button("취소", role: .cancel) {}
        } message: {
            Text("첫 힌트는 무료이고, 다음 힌트부터는 짧은 광고가 나옵니다.")
        }
        .sheet(isPresented: $showStore) { RemoveAdsView() }
    }

    // MARK: - 위쪽

    private var header: some View {
        HStack(spacing: 10) {
            IconButton(systemName: "chevron.left", label: "뒤로") { dismiss() }

            VStack(alignment: .leading, spacing: 1) {
                Text("문제 \(levelIndex + 1)")
                    .font(.system(.title3, design: .rounded, weight: .bold))
                    .foregroundStyle(Theme.text)
                    .accessibilityIdentifier("levelTitle")
                HStack(spacing: 4) {
                    Text("\(chapter + 1)단계")
                    Text(ChapterInfo.of(chapter).title)
                }
                .font(.caption)
                .foregroundStyle(Theme.textSoft)
            }

            Spacer()

            IconButton(systemName: "arrow.counterclockwise", label: "다시 시작") { restart() }
            IconButton(systemName: "lightbulb.fill", label: "힌트", tint: Theme.gold) { useHint() }
                .disabled(showWin)
        }
        .padding(.top, 6)
    }

    /// 단계의 앞쪽 문제에서만 보여 주는 한 줄 안내
    private var tip: some View {
        Group {
            if puzzle.hintsUsed > 0 && puzzle.status.indices.contains(where: { puzzle.silhouette(of: $0) != nil }) {
                Text("점선 모양에 맞춰 조각을 놓아 보세요. 힌트를 한 번 더 누르면 맞춰 드립니다.")
            } else if numberInChapter <= 5 {
                Text(ChapterInfo.of(chapter).tip)
            } else {
                Text(" ")
            }
        }
        .font(.footnote)
        .foregroundStyle(Theme.textSoft)
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity, minHeight: 34)
    }

    // MARK: - 진행

    private func checkSolved() {
        guard !showWin, puzzle.isSolved else { return }
        earnedStars = puzzle.stars
        store.record(level: levelIndex, stars: earnedStars)
        Haptics.success()
        withAnimation(.spring(duration: 0.35).delay(0.45)) { showWin = true }
    }

    /// 문제마다 첫 힌트는 무료, 그다음부터는 광고를 본 뒤에 준다 (광고 제거를 샀으면 바로).
    private func useHint() {
        guard !showWin else { return }
        if puzzle.hintsUsed >= 1 && Ads.shared.isActive {
            askAd = true
        } else {
            applyHint()
        }
    }

    private func applyHint() {
        guard !showWin else { return }
        withAnimation(.snappy(duration: 0.3)) { _ = puzzle.useHint() }
        Haptics.tap()
        checkSolved()
    }

    private func restart() {
        withAnimation(.snappy(duration: 0.25)) {
            puzzle = Puzzle(level: LevelStore.all[levelIndex])
            showWin = false
        }
    }

    private func goToNext() {
        guard let next = store.progress.nextLevel(after: levelIndex) else {
            dismiss()
            return
        }
        withAnimation(.snappy(duration: 0.25)) {
            levelIndex = next
            puzzle = Puzzle(level: LevelStore.all[next])
            showWin = false
        }
    }

    // MARK: - 완성

    private var winOverlay: some View {
        ZStack {
            Color.black.opacity(0.55).ignoresSafeArea()
            VStack(spacing: 18) {
                Text("완성!")
                    .font(.system(size: 34, weight: .heavy, design: .rounded))
                    .foregroundStyle(Theme.text)
                StarsView(count: earnedStars, size: 34)
                Group {
                    if earnedStars == 3 {
                        Text("힌트 없이 풀었어요")
                    } else {
                        Text("힌트를 쓰지 않으면 별 셋을 받을 수 있어요")
                    }
                }
                .font(.footnote)
                .foregroundStyle(Theme.textSoft)

                VStack(spacing: 10) {
                    if store.progress.nextLevel(after: levelIndex) != nil {
                        Button("다음 문제") { goToNext() }
                            .buttonStyle(PrimaryButtonStyle())
                    } else {
                        Text("모든 문제를 풀었습니다!")
                            .font(.headline)
                            .foregroundStyle(Theme.gold)
                    }
                    Button("다시 풀기") { restart() }
                        .buttonStyle(PrimaryButtonStyle(filled: false))
                    Button("목록으로") { dismiss() }
                        .buttonStyle(PrimaryButtonStyle(filled: false))
                }
                .padding(.top, 4)
            }
            .padding(24)
            .frame(maxWidth: 320)
            .background(RoundedRectangle(cornerRadius: 22).fill(Theme.panel))
            .overlay(RoundedRectangle(cornerRadius: 22).strokeBorder(Theme.hairline, lineWidth: 1))
            .padding(.horizontal, 28)
        }
    }
}
