import XCTest
@testable import SymmetryCore

/// 들어 있는 모든 문제가 올바른지 확인한다.
final class LevelTests: XCTestCase {

    func testAtLeastThousandLevels() {
        XCTAssertGreaterThanOrEqual(LevelStore.count, 1000)
        XCTAssertEqual(LevelStore.count, LevelData.raw.split(separator: "\n").count, "읽지 못한 줄이 있음")
        XCTAssertEqual(LevelStore.count % LevelStore.perChapter, 0)
    }

    func testEveryLevelIsWellFormedAndSolvable() {
        for (index, level) in LevelStore.all.enumerated() {
            let name = "\(index + 1)번"
            var puzzle = Puzzle(level: level)

            // 시작 배치: 판 안, 겹침 없음, 아직 어떤 색도 완성되지 않음
            let startCells = puzzle.pieces.flatMap(\.cells)
            XCTAssertTrue(startCells.allSatisfy { $0.x >= 0 && $0.y >= 0 && $0.x < level.width && $0.y < level.height }, name)
            XCTAssertTrue(puzzle.overlaps.isEmpty, name)
            XCTAssertFalse(puzzle.status.contains { $0.isSolved }, "\(name): 시작부터 완성된 색이 있음")
            XCTAssertTrue(level.colors.allSatisfy { $0.pieces.count >= 2 }, name)
            XCTAssertLessThanOrEqual(level.colors.count, 4, name)

            // 조각은 각각 한 덩어리
            for piece in puzzle.pieces {
                XCTAssertTrue(Polyomino.isConnected(Set(piece.cells)), name)
            }

            // 정답 배치: 판 안, 겹침 없음, 모든 색 완성
            puzzle.solveAll()
            let solved = puzzle.pieces.flatMap(\.cells)
            XCTAssertTrue(solved.allSatisfy { $0.x >= 0 && $0.y >= 0 && $0.x < level.width && $0.y < level.height }, name)
            XCTAssertTrue(puzzle.isSolved, "\(name): 정답 배치가 풀이가 아님")

            // 저장된 정답 칸과 실제로 놓인 칸이 같은지
            var id = 0
            for color in level.colors {
                for spec in color.pieces {
                    XCTAssertEqual(Set(puzzle.pieces[id].cells), Set(spec.solution), name)
                    id += 1
                }
            }

            // 뒤집기를 허용하지 않는 문제는 뒤집지 않고 풀려야 한다
            if !level.allowsFlip {
                XCTAssertFalse(puzzle.pieces.contains { $0.mirrored }, "\(name): 뒤집기 없이 풀 수 없음")
            }
        }
    }

    func testNoDuplicateLevels() {
        let lines = LevelData.raw.split(separator: "\n")
        XCTAssertEqual(Set(lines).count, lines.count)
    }

    func testDifficultyGrows() {
        // 챕터가 올라갈수록 조각 수의 평균이 대체로 늘어난다: 앞 세 챕터 < 뒤 세 챕터
        func average(_ chapters: Range<Int>) -> Double {
            let levels = chapters.flatMap { LevelStore.range(ofChapter: $0).map { LevelStore.all[$0] } }
            return Double(levels.reduce(0) { $0 + $1.pieceCount }) / Double(levels.count)
        }
        XCTAssertLessThan(average(0..<3), average(LevelStore.chapterCount - 3..<LevelStore.chapterCount))
        XCTAssertEqual(LevelStore.all[0].pieceCount, 2)
        XCTAssertFalse(LevelStore.all[0].allowsFlip)
    }
}
