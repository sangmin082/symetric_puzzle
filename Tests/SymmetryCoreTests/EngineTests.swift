import XCTest
@testable import SymmetryCore

final class EngineTests: XCTestCase {

    private func cells(_ rows: [String]) -> Set<Cell> {
        var out: Set<Cell> = []
        for (y, row) in rows.enumerated() {
            for (x, ch) in row.enumerated() where ch == "#" { out.insert(Cell(x, y)) }
        }
        return out
    }

    // MARK: - 대칭 판정

    func testMirrorSymmetryAxes() {
        XCTAssertEqual(Polyomino.mirrorSymmetry(cells(["###", ".#."])), .vertical)
        XCTAssertEqual(Polyomino.mirrorSymmetry(cells(["#.", "##", "#."])), .horizontal)
        // ㄱ자 모양: 꺾인 칸을 지나는 대각선이 축이다
        XCTAssertEqual(Polyomino.mirrorSymmetry(cells(["##", "#."])), .diagonal)
        XCTAssertEqual(Polyomino.mirrorSymmetry(cells(["##", ".#"])), .antiDiagonal)
        XCTAssertEqual(Polyomino.mirrorSymmetry(cells(["..#", ".##", "##."])), .diagonal)
    }

    func testAsymmetricShapes() {
        let l = cells(["#.", "#.", "##"])          // L 테트로미노: 대칭 없음
        XCTAssertNil(Polyomino.mirrorSymmetry(l))
        XCTAssertFalse(Polyomino.isPointSymmetric(l))
        let s = cells([".##", "##."])              // S 테트로미노: 점대칭만
        XCTAssertNil(Polyomino.mirrorSymmetry(s))
        XCTAssertTrue(Polyomino.isPointSymmetric(s))
        XCTAssertEqual(Polyomino.symmetry(s, goal: .point), .point)
        XCTAssertNil(Polyomino.symmetry(s, goal: .mirror))
    }

    func testConnectivity() {
        XCTAssertTrue(Polyomino.isConnected(cells(["##", ".#"])))
        XCTAssertFalse(Polyomino.isConnected(cells(["#.", ".#"])), "모서리만 닿은 것은 이어진 것이 아니다")
        XCTAssertFalse(Polyomino.isConnected([]))
    }

    // MARK: - 조각 변환

    func testRotateFourTimesReturns() {
        var puzzle = Puzzle(level: LevelStore.all[150])
        let before = puzzle.pieces[0].cells.sorted()
        // 판 가운데로 옮겨 가장자리 보정이 끼어들지 않게 한다
        for _ in 0..<4 { puzzle.rotate(0) }
        XCTAssertEqual(Polyomino.normalized(puzzle.pieces[0].cells), Polyomino.normalized(before))
    }

    func testRotateIsClockwiseOnScreen() {
        // 기준 칸 오른쪽에 붙은 칸은 한 번 돌리면 아래로 간다
        XCTAssertEqual(Piece.transform([Cell(0, 0), Cell(1, 0)], turns: 1, mirrored: false), [Cell(0, 0), Cell(0, 1)])
        // 뒤집힌 조각: 돌린 뒤 좌우를 뒤집는다
        XCTAssertEqual(Piece.transform([Cell(0, 0), Cell(1, 0)], turns: 0, mirrored: true), [Cell(0, 0), Cell(-1, 0)])
        XCTAssertEqual(Piece.transform([Cell(0, 0), Cell(1, 0)], turns: -1, mirrored: false), [Cell(0, 0), Cell(0, -1)])
    }

    func testRotatingMirroredPieceTurnsClockwise() throws {
        let level = try XCTUnwrap(LevelStore.all.first { $0.allowsFlip })
        var a = Puzzle(level: level), b = Puzzle(level: level)
        // (뒤집고 → 돌리기)와 (반대로 돌리고 → 뒤집기)는 같은 모양이어야 한다: 거울 속에서는 회전 방향이 반대
        a.flip(0); a.rotate(0)
        b.rotate(0); b.rotate(0); b.rotate(0); b.flip(0)
        XCTAssertEqual(Polyomino.normalized(a.pieces[0].cells), Polyomino.normalized(b.pieces[0].cells))
    }

    func testPiecesStayOnBoard() {
        var puzzle = Puzzle(level: LevelStore.all[0])
        puzzle.move(0, by: Cell(-50, -50))
        XCTAssertEqual(Bounds(puzzle.pieces[0].cells)?.minX, 0)
        XCTAssertEqual(Bounds(puzzle.pieces[0].cells)?.minY, 0)
        puzzle.move(0, by: Cell(50, 50))
        XCTAssertEqual(Bounds(puzzle.pieces[0].cells)?.maxX, puzzle.level.width - 1)
        XCTAssertEqual(Bounds(puzzle.pieces[0].cells)?.maxY, puzzle.level.height - 1)
        for _ in 0..<4 {
            puzzle.rotate(0)
            let b = Bounds(puzzle.pieces[0].cells)!
            XCTAssertTrue(b.minX >= 0 && b.minY >= 0 && b.maxX < puzzle.level.width && b.maxY < puzzle.level.height)
        }
    }

    func testFlipIgnoredWhenNotAllowed() {
        var puzzle = Puzzle(level: LevelStore.all[0])
        XCTAssertFalse(puzzle.level.allowsFlip)
        let before = puzzle
        puzzle.flip(0)
        XCTAssertEqual(puzzle, before)
    }

    // MARK: - 판정

    func testFirstLevelSolvedByDragging() {
        // 1번: 세로 막대 두 개. 나란히 붙이면 직사각형(대칭)이 된다.
        var puzzle = Puzzle(level: LevelStore.all[0])
        XCTAssertFalse(puzzle.isSolved)
        let a = Bounds(puzzle.pieces[0].cells)!, b = Bounds(puzzle.pieces[1].cells)!
        puzzle.move(1, by: Cell(a.maxX + 1 - b.minX, a.minY - b.minY))
        XCTAssertTrue(puzzle.isSolved)
        XCTAssertEqual(puzzle.stars, 3)
        XCTAssertNotNil(puzzle.status[0].symmetry)
    }

    func testOverlapBlocksSolve() {
        var puzzle = Puzzle(level: LevelStore.all[0])
        let a = Bounds(puzzle.pieces[0].cells)!, b = Bounds(puzzle.pieces[1].cells)!
        puzzle.move(1, by: Cell(a.minX - b.minX, a.minY - b.minY))   // 완전히 포개기
        XCTAssertFalse(puzzle.overlaps.isEmpty)
        XCTAssertFalse(puzzle.isSolved)
    }

    // MARK: - 힌트

    func testHintsShowShapeThenPlace() {
        var puzzle = Puzzle(level: LevelStore.all[120])   // 두 색
        XCTAssertEqual(puzzle.level.colors.count, 2)
        XCTAssertEqual(puzzle.useHint()?.stage, 1)
        XCTAssertNotNil(puzzle.silhouette(of: 0))
        XCTAssertEqual(puzzle.stars, 2)
        XCTAssertEqual(puzzle.useHint()?.color, 1, "두 번째 힌트는 다른 색의 모양을 보여 준다")
        XCTAssertEqual(puzzle.useHint()?.stage, 2)
        XCTAssertTrue(puzzle.status[0].isSolved)
        XCTAssertNil(puzzle.silhouette(of: 0))
        puzzle.useHint()
        XCTAssertTrue(puzzle.isSolved)
        XCTAssertEqual(puzzle.stars, 1)
        XCTAssertNil(puzzle.useHint())
    }

    /// 어떤 문제든 힌트만 끝까지 눌러도 풀려야 한다 (막히는 문제가 없다는 보장).
    func testHintsAloneSolveEveryLevel() {
        for (index, level) in LevelStore.all.enumerated() {
            var puzzle = Puzzle(level: level)
            // 조각을 일부러 엉뚱하게 흩뜨려 놓고 시작한다
            for piece in puzzle.pieces {
                puzzle.rotate(piece.id)
                puzzle.move(piece.id, by: Cell(piece.id % 2 == 0 ? 3 : -3, piece.id % 3 == 0 ? -2 : 2))
            }
            var guardCount = 0
            while !puzzle.isSolved, puzzle.useHint() != nil, guardCount < 20 { guardCount += 1 }
            XCTAssertTrue(puzzle.isSolved, "\(index + 1)번이 힌트로 풀리지 않음")
            XCTAssertTrue(puzzle.overlaps.isEmpty)
        }
    }
}
