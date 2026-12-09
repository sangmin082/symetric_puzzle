import SwiftUI

/// 서바이벌: 제한 시간 안에 연달아 푼다. 풀 때마다 시간이 늘고, 시간이 다 되면 탈락.
struct SurvivalScreen: View {
    @EnvironmentObject private var store: ProgressStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase

    @State private var puzzle: Puzzle
    @State private var round = 0            // 지금까지 푼 문제 수
    @State private var remaining = Survival.startSeconds
    @State private var bonusFlash: Int? = nil
    @State private var isOver = false
    @State private var isNewBest = false

    private let ticker = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    init() {
        var rng = SystemRandomNumberGenerator()
        _puzzle = State(initialValue: Puzzle(level: LevelStore.all[Survival.levelIndex(round: 0, using: &rng)]))
    }

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            VStack(spacing: 14) {
                ScreenHeader(title: Text("서바이벌"), subtitle: Text("\(round)문제 통과")) {
                    timerBadge
                }
                PlayArea(puzzle: $puzzle, isLocked: isOver, onChange: checkSolved)
                Text("힌트는 없습니다. 풀 때마다 시간이 늘어납니다.")
                    .font(.footnote)
                    .foregroundStyle(Theme.textSoft)
                    .frame(minHeight: 34)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 10)

            if isOver {
                overOverlay
                    .transition(.opacity.combined(with: .scale(scale: 0.92)))
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .gameCenterHelp()
        .onReceive(ticker) { _ in tick() }
    }

    private var timerBadge: some View {
        HStack(spacing: 6) {
            if let bonusFlash {
                Text(verbatim: "+\(bonusFlash)")
                    .font(.system(.subheadline, design: .rounded, weight: .bold))
                    .foregroundStyle(Theme.gold)
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
            }
            Image(systemName: "timer")
            Text(verbatim: String(format: "%d:%02d", remaining / 60, remaining % 60))
                .font(.system(.title3, design: .rounded, weight: .bold))
                .monospacedDigit()
                .accessibilityIdentifier("timer")
        }
        .foregroundStyle(remaining <= 10 ? Theme.danger : Theme.text)
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .background(Capsule().fill(Theme.panel))
    }

    // MARK: - 진행

    private func tick() {
        guard !isOver, scenePhase == .active else { return }
        if remaining > 0 { remaining -= 1 }
        if remaining == 0 {
            isNewBest = store.recordSurvival(rounds: round)
            Haptics.failure()
            withAnimation(.spring(duration: 0.35)) { isOver = true }
        }
    }

    private func checkSolved() {
        guard !isOver, puzzle.isSolved else { return }
        let bonus = Survival.bonusSeconds(for: puzzle.level)
        round += 1
        remaining += bonus
        Haptics.success()
        withAnimation(.snappy(duration: 0.2)) { bonusFlash = bonus }
        let solvedRound = round
        // 완성된 모양과 대칭축을 잠깐 보여 준 뒤 다음 문제로
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) {
            guard !isOver, round == solvedRound else { return }
            var rng = SystemRandomNumberGenerator()
            withAnimation(.snappy(duration: 0.25)) {
                puzzle = Puzzle(level: LevelStore.all[Survival.levelIndex(round: round, using: &rng)])
                bonusFlash = nil
            }
        }
    }

    private func restart() {
        var rng = SystemRandomNumberGenerator()
        withAnimation(.snappy(duration: 0.25)) {
            round = 0
            remaining = Survival.startSeconds
            bonusFlash = nil
            puzzle = Puzzle(level: LevelStore.all[Survival.levelIndex(round: 0, using: &rng)])
            isOver = false
        }
    }

    // MARK: - 탈락

    private var overOverlay: some View {
        ZStack {
            Color.black.opacity(0.6).ignoresSafeArea()
            VStack(spacing: 16) {
                Text("탈락")
                    .font(.system(size: 38, weight: .heavy, design: .rounded))
                    .foregroundStyle(Theme.danger)
                Text("\(round)문제 통과")
                    .font(.system(.title2, design: .rounded, weight: .bold))
                    .foregroundStyle(Theme.text)
                Group {
                    if isNewBest {
                        Text("최고 기록!")
                            .foregroundStyle(Theme.gold)
                    } else {
                        Text("최고 기록 \(store.survivalBest)문제")
                            .foregroundStyle(Theme.textSoft)
                    }
                }
                .font(.subheadline)

                VStack(spacing: 10) {
                    Button("다시 도전") { restart() }
                        .buttonStyle(PrimaryButtonStyle())
                    Button {
                        GameCenter.shared.showLeaderboard(Leaderboards.survival)
                    } label: {
                        Label("순위표 보기", systemImage: "trophy.fill")
                    }
                    .buttonStyle(PrimaryButtonStyle(filled: false))
                    Button("그만하기") { dismiss() }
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
