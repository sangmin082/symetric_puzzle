import SwiftUI

/// 진행 상황(문제별 별, 서바이벌 최고 기록)을 UserDefaults에 저장하고 화면에 알린다.
@MainActor
final class ProgressStore: ObservableObject {
    @Published private(set) var progress: GameProgress
    @Published private(set) var survivalBest: Int
    /// 단계별 타임어택 최고 기록 (1/100초, 0 = 기록 없음)
    @Published private(set) var timeAttackBest: [Int]

    private let defaults: UserDefaults
    private let isDemo: Bool
    private static let starsKey = "progress.stars"
    private static let survivalKey = "survival.best"
    private static let timeAttackKey = "timeattack.best"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        // UI 테스트·스크린샷용 실행 인자: -resetProgress YES (처음 상태), -demoProgress YES (여러 단계가 열린 상태)
        if defaults.bool(forKey: "resetProgress") {
            defaults.removeObject(forKey: Self.starsKey)
            defaults.removeObject(forKey: Self.survivalKey)
            defaults.removeObject(forKey: Self.timeAttackKey)
        }
        isDemo = defaults.bool(forKey: "demoProgress")
        if isDemo {
            var demo = GameProgress()
            for chapter in 0..<LevelStore.chapterCount {
                let solved = max(24, 100 - chapter * 9)
                for (offset, index) in LevelStore.range(ofChapter: chapter).prefix(solved).enumerated() {
                    demo.record(level: index, stars: (offset * 7 + chapter) % 5 == 0 ? 2 : 3)
                }
            }
            progress = demo
            survivalBest = 9
            timeAttackBest = (0..<LevelStore.chapterCount).map { $0 < 8 ? 4215 + $0 * 2731 : 0 }
        } else {
            progress = GameProgress(encoded: defaults.string(forKey: Self.starsKey) ?? "")
            survivalBest = defaults.integer(forKey: Self.survivalKey)
            let saved = defaults.array(forKey: Self.timeAttackKey) as? [Int] ?? []
            timeAttackBest = (0..<LevelStore.chapterCount).map { $0 < saved.count ? saved[$0] : 0 }
        }
    }

    func record(level index: Int, stars: Int) {
        progress.record(level: index, stars: stars)
        if !isDemo { defaults.set(progress.encoded, forKey: Self.starsKey) }
    }

    /// 서바이벌 기록(푼 문제 수). 최고 기록을 넘으면 true. Game Center 순위표에도 올린다.
    @discardableResult
    func recordSurvival(rounds: Int) -> Bool {
        if rounds > 0 { GameCenter.shared.submit(rounds, to: Leaderboards.survival) }
        guard rounds > survivalBest else { return false }
        survivalBest = rounds
        if !isDemo { defaults.set(rounds, forKey: Self.survivalKey) }
        return true
    }

    /// 타임어택 기록(1/100초). 최고 기록을 줄이면 true. Game Center 순위표에도 올린다.
    @discardableResult
    func recordTimeAttack(chapter: Int, centiseconds: Int) -> Bool {
        guard timeAttackBest.indices.contains(chapter), centiseconds > 0 else { return false }
        GameCenter.shared.submit(centiseconds, to: Leaderboards.timeAttack(chapter: chapter))
        guard timeAttackBest[chapter] == 0 || centiseconds < timeAttackBest[chapter] else { return false }
        timeAttackBest[chapter] = centiseconds
        if !isDemo { defaults.set(timeAttackBest, forKey: Self.timeAttackKey) }
        return true
    }

    /// 기기에 남아 있는 최고 기록을 Game Center에 다시 올린다 (로그인 전에 세운 기록이 빠지지 않게).
    func submitBestScores() {
        guard !isDemo else { return }
        if survivalBest > 0 { GameCenter.shared.submit(survivalBest, to: Leaderboards.survival) }
        for (chapter, best) in timeAttackBest.enumerated() where best > 0 {
            GameCenter.shared.submit(best, to: Leaderboards.timeAttack(chapter: chapter))
        }
    }
}
