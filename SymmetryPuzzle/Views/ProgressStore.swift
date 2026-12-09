import SwiftUI

/// 진행 상황(문제별 별, 서바이벌 최고 기록)을 UserDefaults에 저장하고 화면에 알린다.
@MainActor
final class ProgressStore: ObservableObject {
    @Published private(set) var progress: GameProgress
    @Published private(set) var survivalBest: Int

    private let defaults: UserDefaults
    private let isDemo: Bool
    private static let starsKey = "progress.stars"
    private static let survivalKey = "survival.best"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        // UI 테스트·스크린샷용 실행 인자: -resetProgress YES (처음 상태), -demoProgress YES (여러 단계가 열린 상태)
        if defaults.bool(forKey: "resetProgress") {
            defaults.removeObject(forKey: Self.starsKey)
            defaults.removeObject(forKey: Self.survivalKey)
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
        } else {
            progress = GameProgress(encoded: defaults.string(forKey: Self.starsKey) ?? "")
            survivalBest = defaults.integer(forKey: Self.survivalKey)
        }
    }

    func record(level index: Int, stars: Int) {
        progress.record(level: index, stars: stars)
        if !isDemo { defaults.set(progress.encoded, forKey: Self.starsKey) }
    }

    /// 서바이벌 기록(푼 문제 수). 최고 기록을 넘으면 true.
    @discardableResult
    func recordSurvival(rounds: Int) -> Bool {
        guard rounds > survivalBest else { return false }
        survivalBest = rounds
        if !isDemo { defaults.set(rounds, forKey: Self.survivalKey) }
        return true
    }
}
