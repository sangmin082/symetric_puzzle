/// 판 위의 한 칸. x는 오른쪽, y는 아래쪽으로 커진다.
struct Cell: Hashable, Comparable {
    var x: Int
    var y: Int

    init(_ x: Int, _ y: Int) {
        self.x = x
        self.y = y
    }

    static func + (a: Cell, b: Cell) -> Cell { Cell(a.x + b.x, a.y + b.y) }
    static func - (a: Cell, b: Cell) -> Cell { Cell(a.x - b.x, a.y - b.y) }
    static func < (a: Cell, b: Cell) -> Bool { (a.y, a.x) < (b.y, b.x) }

    /// 변을 맞댄 네 이웃
    var neighbors: [Cell] { [Cell(x + 1, y), Cell(x - 1, y), Cell(x, y + 1), Cell(x, y - 1)] }
}

/// 칸 묶음을 둘러싼 직사각형
struct Bounds: Equatable {
    var minX: Int, minY: Int, maxX: Int, maxY: Int
    var width: Int { maxX - minX + 1 }
    var height: Int { maxY - minY + 1 }

    init?<S: Sequence>(_ cells: S) where S.Element == Cell {
        var iterator = cells.makeIterator()
        guard let first = iterator.next() else { return nil }
        minX = first.x; maxX = first.x; minY = first.y; maxY = first.y
        while let c = iterator.next() {
            minX = min(minX, c.x); maxX = max(maxX, c.x)
            minY = min(minY, c.y); maxY = max(maxY, c.y)
        }
    }
}

/// 모양이 가진 대칭. 화면에 대칭축을 그릴 때도 쓴다.
enum Symmetry: Equatable {
    case vertical        // 세로축(좌우 대칭)
    case horizontal      // 가로축(상하 대칭)
    case diagonal        // ↘ 대각선
    case antiDiagonal    // ↙ 대각선
    case point           // 점대칭(반 바퀴 돌려도 같음)
}

/// 색마다 만들어야 하는 대칭의 종류
enum Goal: Character {
    case mirror = "m"    // 거울 대칭(선대칭)
    case point = "p"     // 점대칭
}

enum Polyomino {
    /// 왼쪽 위가 (0, 0)이 되도록 옮기고 정렬한다 — 위치와 무관하게 모양만 비교할 때 쓴다.
    static func normalized(_ cells: [Cell]) -> [Cell] {
        guard let b = Bounds(cells) else { return [] }
        return cells.map { Cell($0.x - b.minX, $0.y - b.minY) }.sorted()
    }

    /// 모든 칸이 변으로 이어져 한 덩어리인가
    static func isConnected(_ cells: Set<Cell>) -> Bool {
        guard let first = cells.first else { return false }
        var seen: Set<Cell> = [first]
        var stack = [first]
        while let c = stack.popLast() {
            for n in c.neighbors where cells.contains(n) && !seen.contains(n) {
                seen.insert(n)
                stack.append(n)
            }
        }
        return seen.count == cells.count
    }

    /// 거울 대칭이면 그 축을 돌려준다 (세로 → 가로 → 대각선 순으로 먼저 찾은 것).
    static func mirrorSymmetry(_ cells: Set<Cell>) -> Symmetry? {
        guard let b = Bounds(cells) else { return nil }
        if cells.allSatisfy({ cells.contains(Cell(b.minX + b.maxX - $0.x, $0.y)) }) { return .vertical }
        if cells.allSatisfy({ cells.contains(Cell($0.x, b.minY + b.maxY - $0.y)) }) { return .horizontal }
        // 대각선 대칭은 둘러싼 직사각형이 정사각형일 때만 가능하다
        guard b.width == b.height else { return nil }
        if cells.allSatisfy({ cells.contains(Cell(b.minX + ($0.y - b.minY), b.minY + ($0.x - b.minX))) }) { return .diagonal }
        if cells.allSatisfy({ cells.contains(Cell(b.maxX - ($0.y - b.minY), b.maxY - ($0.x - b.minX))) }) { return .antiDiagonal }
        return nil
    }

    /// 가운데를 중심으로 반 바퀴 돌려도 같은 모양인가
    static func isPointSymmetric(_ cells: Set<Cell>) -> Bool {
        guard let b = Bounds(cells) else { return false }
        return cells.allSatisfy { cells.contains(Cell(b.minX + b.maxX - $0.x, b.minY + b.maxY - $0.y)) }
    }

    /// 목표를 만족하는 대칭 (없으면 nil)
    static func symmetry(_ cells: Set<Cell>, goal: Goal) -> Symmetry? {
        switch goal {
        case .mirror: return mirrorSymmetry(cells)
        case .point: return isPointSymmetric(cells) ? .point : nil
        }
    }
}
