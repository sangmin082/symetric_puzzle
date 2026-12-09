import SwiftUI

/// 타임어택 단계 고르기
struct TimeAttackListView: View {
    @EnvironmentObject private var store: ProgressStore

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            VStack(spacing: 12) {
                ScreenHeader(title: Text("타임어택"), subtitle: Text("\(TimeAttack.puzzleCount)문제를 힌트 없이 가장 빨리")) {
                    IconButton(systemName: "trophy.fill", label: "순위표", tint: Theme.gold) {
                        GameCenter.shared.showLeaderboard()
                    }
                }
                .padding(.horizontal, 16)
                ScrollView {
                    VStack(spacing: 10) {
                        ForEach(0..<LevelStore.chapterCount, id: \.self) { chapter in
                            row(chapter)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 24)
                }
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .gameCenterHelp()
    }

    @ViewBuilder
    private func row(_ chapter: Int) -> some View {
        if store.progress.isChapterUnlocked(chapter) {
            NavigationLink {
                TimeAttackScreen(chapter: chapter)
            } label: {
                card(chapter, unlocked: true)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("timeattack-\(chapter + 1)")
        } else {
            card(chapter, unlocked: false)
        }
    }

    private func card(_ chapter: Int, unlocked: Bool) -> some View {
        let best = store.timeAttackBest[chapter]
        return HStack(spacing: 14) {
            Text(verbatim: "\(chapter + 1)")
                .font(.system(size: 22, weight: .heavy, design: .rounded))
                .foregroundStyle(unlocked ? Theme.background : Theme.textSoft)
                .frame(width: 46, height: 46)
                .background(RoundedRectangle(cornerRadius: 12).fill(unlocked ? Theme.piece(chapter) : Theme.board))

            VStack(alignment: .leading, spacing: 4) {
                Text(ChapterInfo.of(chapter).title)
                    .font(.system(.headline, design: .rounded))
                    .foregroundStyle(Theme.text)
                Group {
                    if !unlocked {
                        Text("앞 단계에서 \(GameProgress.solvesToUnlockChapter)문제를 풀면 열립니다")
                    } else if best == 0 {
                        Text("기록 없음")
                    } else {
                        Text("최고 기록")
                    }
                }
                .font(.caption)
                .foregroundStyle(Theme.textSoft)
            }

            Spacer(minLength: 0)

            if !unlocked {
                Image(systemName: "lock.fill").foregroundStyle(Theme.textSoft)
            } else if best > 0 {
                Text(verbatim: TimeAttack.format(centiseconds: best))
                    .font(.system(.title3, design: .rounded, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(Theme.gold)
            } else {
                Image(systemName: "chevron.right").foregroundStyle(Theme.textSoft)
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 16).fill(Theme.panel))
        .opacity(unlocked ? 1 : 0.6)
        .contentShape(Rectangle())
    }
}

/// 타임어택: 한 단계에서 뽑은 문제들을 연달아 풀며 걸린 시간을 잰다.
struct TimeAttackScreen: View {
    let chapter: Int

    @EnvironmentObject private var store: ProgressStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase

    @State private var levels: [Int]
    @State private var position = 0
    @State private var puzzle: Puzzle
    /// 시계: 멈춰 있던 동안을 빼기 위해 누적 시간과 마지막으로 다시 돌기 시작한 때를 따로 둔다
    @State private var accumulated: TimeInterval = 0
    @State private var resumedAt: Date? = Date()
    @State private var finalTime: Int? = nil     // 1/100초
    @State private var isNewBest = false

    init(chapter: Int) {
        self.chapter = chapter
        var rng = SystemRandomNumberGenerator()
        let picks = TimeAttack.levelIndices(chapter: chapter, using: &rng)
        _levels = State(initialValue: picks)
        _puzzle = State(initialValue: Puzzle(level: LevelStore.all[picks[0]]))
    }

    private func elapsed(at date: Date) -> TimeInterval {
        accumulated + (resumedAt.map { max(date.timeIntervalSince($0), 0) } ?? 0)
    }

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            VStack(spacing: 14) {
                ScreenHeader(title: Text(ChapterInfo.of(chapter).title),
                             subtitle: Text("타임어택 \(min(position + 1, levels.count)) / \(levels.count)")) {
                    clock
                }
                PlayArea(puzzle: $puzzle, isLocked: finalTime != nil, onChange: checkSolved)
                Text("힌트는 없습니다. 열 문제를 모두 풀 때까지 시계가 돕니다.")
                    .font(.footnote)
                    .foregroundStyle(Theme.textSoft)
                    .frame(minHeight: 34)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 10)

            if let finalTime {
                resultOverlay(finalTime)
                    .transition(.opacity.combined(with: .scale(scale: 0.92)))
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .gameCenterHelp()
        .onChange(of: scenePhase) {
            // 앱이 뒤로 가 있는 동안은 시계를 멈춘다
            if scenePhase == .active {
                if resumedAt == nil && finalTime == nil { resumedAt = Date() }
            } else if let started = resumedAt {
                accumulated += max(Date().timeIntervalSince(started), 0)
                resumedAt = nil
            }
        }
    }

    private var clock: some View {
        HStack(spacing: 6) {
            Image(systemName: "stopwatch")
            TimelineView(.periodic(from: .now, by: 0.1)) { context in
                Text(verbatim: TimeAttack.format(centiseconds: finalTime ?? Int(elapsed(at: context.date) * 100)))
                    .font(.system(.title3, design: .rounded, weight: .bold))
                    .monospacedDigit()
            }
        }
        .foregroundStyle(Theme.text)
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .background(Capsule().fill(Theme.panel))
        .accessibilityIdentifier("clock")
    }

    // MARK: - 진행

    private func checkSolved() {
        guard finalTime == nil, puzzle.isSolved else { return }
        Haptics.success()
        let solvedPosition = position
        if solvedPosition + 1 >= levels.count {
            // 마지막 문제를 푼 순간에 시계를 멈춘다
            let time = max(Int(elapsed(at: Date()) * 100), 1)
            accumulated = Double(time) / 100
            resumedAt = nil
            isNewBest = store.recordTimeAttack(chapter: chapter, centiseconds: time)
            withAnimation(.spring(duration: 0.35).delay(0.45)) { finalTime = time }
            return
        }
        // 완성된 모양을 잠깐 보여 준 뒤 다음 문제로
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
            guard finalTime == nil, position == solvedPosition else { return }
            withAnimation(.snappy(duration: 0.25)) {
                position = solvedPosition + 1
                puzzle = Puzzle(level: LevelStore.all[levels[position]])
            }
        }
    }

    private func restart() {
        var rng = SystemRandomNumberGenerator()
        let picks = TimeAttack.levelIndices(chapter: chapter, using: &rng)
        withAnimation(.snappy(duration: 0.25)) {
            levels = picks
            position = 0
            puzzle = Puzzle(level: LevelStore.all[picks[0]])
            finalTime = nil
            isNewBest = false
        }
        accumulated = 0
        resumedAt = Date()
    }

    // MARK: - 결과

    private func resultOverlay(_ time: Int) -> some View {
        ZStack {
            Color.black.opacity(0.6).ignoresSafeArea()
            VStack(spacing: 14) {
                Text("기록")
                    .font(.system(.headline, design: .rounded))
                    .foregroundStyle(Theme.textSoft)
                Text(verbatim: TimeAttack.format(centiseconds: time))
                    .font(.system(size: 44, weight: .heavy, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(Theme.text)
                    .accessibilityIdentifier("finalTime")
                Group {
                    if isNewBest {
                        Text("최고 기록!")
                            .foregroundStyle(Theme.gold)
                    } else {
                        HStack(spacing: 5) {
                            Text("최고 기록")
                            Text(verbatim: TimeAttack.format(centiseconds: store.timeAttackBest[chapter]))
                                .monospacedDigit()
                        }
                        .foregroundStyle(Theme.textSoft)
                    }
                }
                .font(.subheadline)

                VStack(spacing: 10) {
                    Button("다시 도전") { restart() }
                        .buttonStyle(PrimaryButtonStyle())
                    Button {
                        GameCenter.shared.showLeaderboard(Leaderboards.timeAttack(chapter: chapter))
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
