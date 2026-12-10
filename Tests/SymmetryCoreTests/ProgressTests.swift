import XCTest
@testable import SymmetryCore

final class ProgressTests: XCTestCase {

    func testFreshProgress() {
        let progress = GameProgress()
        XCTAssertEqual(progress.nextLevel, 0)
        XCTAssertTrue(progress.isUnlocked(0))
        XCTAssertTrue(progress.isUnlocked(2), "안 푼 문제 세 개까지는 열려 있다")
        XCTAssertFalse(progress.isUnlocked(3))
        XCTAssertFalse(progress.isChapterUnlocked(1))
        XCTAssertFalse(progress.isUnlocked(LevelStore.perChapter))
    }

    func testSolvingOpensNext() {
        var progress = GameProgress()
        progress.record(level: 0, stars: 2)
        XCTAssertTrue(progress.isUnlocked(3))
        XCTAssertFalse(progress.isUnlocked(4))
        XCTAssertEqual(progress.nextLevel, 1)
        XCTAssertEqual(progress.nextLevel(after: 1), 2)
        progress.record(level: 0, stars: 1)
        XCTAssertEqual(progress.stars[0], 2, "더 나쁜 기록으로 덮어쓰지 않는다")
        progress.record(level: 0, stars: 3)
        XCTAssertEqual(progress.stars[0], 3)
    }

    func testChapterUnlock() {
        var progress = GameProgress()
        for i in 0..<GameProgress.solvesToUnlockChapter - 1 { progress.record(level: i, stars: 3) }
        XCTAssertFalse(progress.isChapterUnlocked(1))
        progress.record(level: GameProgress.solvesToUnlockChapter - 1, stars: 3)
        XCTAssertTrue(progress.isChapterUnlocked(1))
        XCTAssertTrue(progress.isUnlocked(LevelStore.perChapter))
        XCTAssertFalse(progress.isChapterUnlocked(2))
    }

    func testEncodingRoundTrip() {
        var progress = GameProgress()
        progress.record(level: 0, stars: 3)
        progress.record(level: 5, stars: 1)
        progress.record(level: LevelStore.count - 1, stars: 2)
        XCTAssertEqual(GameProgress(encoded: progress.encoded), progress)
        XCTAssertEqual(GameProgress(encoded: "39x"), { var p = GameProgress(); p.record(level: 0, stars: 3); p.record(level: 1, stars: 3); return p }())
        XCTAssertEqual(GameProgress(encoded: "").solvedCount, 0)
    }

    func testAllSolved() {
        var progress = GameProgress()
        for i in 0..<LevelStore.count { progress.record(level: i, stars: 3) }
        XCTAssertNil(progress.nextLevel)
        XCTAssertEqual(progress.totalStars, LevelStore.count * 3)
    }

    func testSurvivalGetsHarder() {
        var rng = SystemRandomNumberGenerator()
        XCTAssertEqual(LevelStore.chapter(of: Survival.levelIndex(round: 0, using: &rng)), 0)
        XCTAssertEqual(LevelStore.chapter(of: Survival.levelIndex(round: 5, using: &rng)), 2)
        XCTAssertEqual(LevelStore.chapter(of: Survival.levelIndex(round: 999, using: &rng)), LevelStore.chapterCount - 1)
        XCTAssertGreaterThan(Survival.bonusSeconds(for: LevelStore.all[LevelStore.count - 1]), Survival.bonusSeconds(for: LevelStore.all[0]))
    }
}

final class TimeAttackTests: XCTestCase {

    func testPicksOnePuzzlePerBand() {
        var rng = SystemRandomNumberGenerator()
        for chapter in 0..<LevelStore.chapterCount {
            let picks = TimeAttack.levelIndices(chapter: chapter, using: &rng)
            XCTAssertEqual(picks.count, TimeAttack.puzzleCount)
            XCTAssertEqual(picks, picks.sorted(), "쉬운 구간부터 차례로")
            XCTAssertEqual(Set(picks).count, picks.count)
            for (i, index) in picks.enumerated() {
                XCTAssertEqual(LevelStore.chapter(of: index), chapter)
                XCTAssertEqual((index - chapter * LevelStore.perChapter) / 10, i)
            }
        }
    }

    func testTimeFormat() {
        XCTAssertEqual(TimeAttack.format(centiseconds: 0), "0:00.00")
        XCTAssertEqual(TimeAttack.format(centiseconds: 905), "0:09.05")
        XCTAssertEqual(TimeAttack.format(centiseconds: 8345), "1:23.45")
        XCTAssertEqual(TimeAttack.format(centiseconds: 60000), "10:00.00")
    }

    func testLeaderboardIDs() {
        XCTAssertEqual(Leaderboards.timeAttack(chapter: 0), "com.symmetrypuzzle.game.timeattack.01")
        XCTAssertEqual(Leaderboards.timeAttack(chapter: 11), "com.symmetrypuzzle.game.timeattack.12")
        XCTAssertEqual(Leaderboards.all.count, LevelStore.chapterCount + 1)
        XCTAssertEqual(Set(Leaderboards.all).count, Leaderboards.all.count)
    }
}
