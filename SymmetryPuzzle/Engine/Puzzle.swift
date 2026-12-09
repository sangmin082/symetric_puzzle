/// 판 위의 조각 하나.
/// 모양(`shape`)은 기준 칸(pivot)을 (0, 0)으로 한 상대 좌표이고, 돌리기·뒤집기는 기준 칸을 축으로 한다.
/// 화면의 변환 순서와 같게 "시계 방향으로 turns번 돌린 뒤, mirrored면 좌우를 뒤집는다"로 정의한다.
struct Piece: Equatable, Identifiable {
    let id: Int
    let color: Int
    let shape: [Cell]
    var pivot: Cell            // 기준 칸이 판에서 놓인 자리
    var turns: Int = 0         // 누적 회전 수(음수 가능) — 화면 애니메이션이 이어지도록 4로 나누지 않고 둔다
    var mirrored = false

    /// 지금 차지하고 있는 판의 칸들
    var cells: [Cell] {
        Piece.transform(shape, turns: turns, mirrored: mirrored).map { $0 + pivot }
    }

    static func transform(_ shape: [Cell], turns: Int, mirrored: Bool) -> [Cell] {
        let quarter = ((turns % 4) + 4) % 4
        return shape.map { cell in
            var c = cell
            for _ in 0..<quarter { c = Cell(-c.y, c.x) }   // 화면(y가 아래)에서 시계 방향 90°
            return mirrored ? Cell(-c.x, c.y) : c
        }
    }
}

/// 한 색의 현재 상태
struct ColorStatus: Equatable {
    var goal: Goal
    var isSolved: Bool
    var symmetry: Symmetry?     // 완성됐을 때 찾은 대칭
    var bounds: Bounds?         // 완성된 모양을 둘러싼 직사각형 (대칭축을 그릴 자리)
}

/// 진행 중인 한 문제. 조각을 옮기고 돌리며, 색마다 완성됐는지 판정한다.
struct Puzzle: Equatable {
    let level: Level
    private(set) var pieces: [Piece]
    /// 색마다 받은 힌트 단계: 0 없음, 1 완성 모양 보기, 2 조각을 맞춰 줌
    private(set) var hintStage: [Int]
    private(set) var hintsUsed = 0

    /// 정답 배치 (조각 id 순서)
    private let solutionCells: [[Cell]]

    init(level: Level) {
        self.level = level
        var pieces: [Piece] = []
        var solutions: [[Cell]] = []
        for (colorIndex, color) in level.colors.enumerated() {
            for spec in color.pieces {
                let pivot = Puzzle.pivot(of: spec.start)
                pieces.append(Piece(id: pieces.count, color: colorIndex,
                                    shape: spec.start.map { $0 - pivot }, pivot: pivot))
                solutions.append(spec.solution)
            }
        }
        self.pieces = pieces
        self.solutionCells = solutions
        self.hintStage = Array(repeating: 0, count: level.colors.count)
    }

    /// 무게중심에 가장 가까운 칸을 기준 칸으로 삼는다 (돌릴 때 제자리에서 도는 느낌이 나도록).
    private static func pivot(of cells: [Cell]) -> Cell {
        let n = cells.count
        let sx = cells.reduce(0) { $0 + $1.x }, sy = cells.reduce(0) { $0 + $1.y }
        return cells.min { a, b in
            let da = (a.x * n - sx) * (a.x * n - sx) + (a.y * n - sy) * (a.y * n - sy)
            let db = (b.x * n - sx) * (b.x * n - sx) + (b.y * n - sy) * (b.y * n - sy)
            return da != db ? da < db : a < b
        }!
    }

    // MARK: - 조작

    /// 조각을 (dx, dy)칸 옮긴다. 판 밖으로 나가면 안쪽으로 밀어 넣는다.
    mutating func move(_ id: Int, by delta: Cell) {
        pieces[id].pivot = pieces[id].pivot + delta
        clamp(id)
    }

    /// 시계 방향으로 90° 돌린다.
    mutating func rotate(_ id: Int) {
        // 뒤집힌 조각은 변환 순서상 반대로 돌려야 화면에서 시계 방향이 된다
        pieces[id].turns += pieces[id].mirrored ? -1 : 1
        clamp(id)
    }

    /// 좌우로 뒤집는다. 뒤집기를 허용하지 않는 문제에서는 아무 일도 하지 않는다.
    mutating func flip(_ id: Int) {
        guard level.allowsFlip else { return }
        pieces[id].mirrored.toggle()
        clamp(id)
    }

    private mutating func clamp(_ id: Int) {
        guard let b = Bounds(pieces[id].cells) else { return }
        var shift = Cell(0, 0)
        if b.minX < 0 { shift.x = -b.minX } else if b.maxX >= level.width { shift.x = level.width - 1 - b.maxX }
        if b.minY < 0 { shift.y = -b.minY } else if b.maxY >= level.height { shift.y = level.height - 1 - b.maxY }
        pieces[id].pivot = pieces[id].pivot + shift
    }

    // MARK: - 판정

    /// 두 조각 이상이 겹친 칸
    var overlaps: Set<Cell> {
        var seen: Set<Cell> = [], twice: Set<Cell> = []
        for piece in pieces {
            for cell in piece.cells where !seen.insert(cell).inserted { twice.insert(cell) }
        }
        return twice
    }

    /// 색마다: 겹침 없이 한 덩어리로 이어져 있고 목표 대칭을 이루면 완성.
    var status: [ColorStatus] {
        let overlapping = overlaps
        return level.colors.indices.map { colorIndex in
            let goal = level.colors[colorIndex].goal
            let cells = pieces.filter { $0.color == colorIndex }.flatMap(\.cells)
            let set = Set(cells)
            guard set.count == cells.count, set.isDisjoint(with: overlapping), Polyomino.isConnected(set),
                  let symmetry = Polyomino.symmetry(set, goal: goal) else {
                return ColorStatus(goal: goal, isSolved: false, symmetry: nil, bounds: nil)
            }
            return ColorStatus(goal: goal, isSolved: true, symmetry: symmetry, bounds: Bounds(set))
        }
    }

    var isSolved: Bool { status.allSatisfy(\.isSolved) }

    /// 힌트를 쓴 만큼 별이 줄어든다: 0번 ★★★, 1번 ★★, 그 이상 ★
    var stars: Int { hintsUsed == 0 ? 3 : hintsUsed == 1 ? 2 : 1 }

    // MARK: - 힌트

    /// 다음 힌트가 무엇을 할지 (없으면 nil — 이미 다 풀었음)
    var nextHint: (color: Int, stage: Int)? {
        let unsolved = status.indices.filter { !status[$0].isSolved }
        // 아직 힌트를 안 쓴 색이 있으면 그 색의 완성 모양부터 보여 주고, 다 보여 줬으면 조각을 맞춰 준다
        if let color = unsolved.first(where: { hintStage[$0] == 0 }) { return (color, 1) }
        if let color = unsolved.first { return (color, 2) }
        return nil
    }

    /// 힌트로 보여 줄 완성 모양(정답 배치의 칸들). 모양 보기 단계인 색만.
    func silhouette(of color: Int) -> Set<Cell>? {
        guard hintStage[color] == 1 else { return nil }
        return Set(pieces.filter { $0.color == color }.flatMap { solutionCells[$0.id] })
    }

    /// 힌트를 한 번 쓴다. 1단계는 완성 모양을 보여 주고, 2단계는 그 색 조각을 정답 자리에 놓는다.
    @discardableResult
    mutating func useHint() -> (color: Int, stage: Int)? {
        guard let hint = nextHint else { return nil }
        hintsUsed += 1
        hintStage[hint.color] = hint.stage
        if hint.stage == 2 { placeSolution(of: hint.color) }
        return hint
    }

    /// 한 색의 조각을 모두 정답 자리에 놓고, 그 자리를 막고 있던 다른 조각은 빈 곳으로 비킨다.
    private mutating func placeSolution(of color: Int) {
        for piece in pieces where piece.color == color {
            place(piece.id, onto: solutionCells[piece.id])
        }
        let target = Set(pieces.filter { $0.color == color }.flatMap(\.cells))
        for piece in pieces where piece.color != color && !target.isDisjoint(with: piece.cells) {
            moveAside(piece.id)
        }
    }

    /// 조각을 돌리고 뒤집어 주어진 칸들에 정확히 놓는다.
    private mutating func place(_ id: Int, onto target: [Cell]) {
        let wanted = Polyomino.normalized(target)
        guard let targetBounds = Bounds(target) else { return }
        for mirrored in [pieces[id].mirrored, !pieces[id].mirrored] {
            for extra in 0..<4 {
                // 지금 방향에서 가장 적게 도는 쪽부터 찾는다
                let turns = pieces[id].turns + [0, 1, -1, 2][extra]
                let cells = Piece.transform(pieces[id].shape, turns: turns, mirrored: mirrored)
                guard Polyomino.normalized(cells) == wanted, let b = Bounds(cells) else { continue }
                pieces[id].turns = turns
                pieces[id].mirrored = mirrored
                pieces[id].pivot = Cell(targetBounds.minX - b.minX, targetBounds.minY - b.minY)
                return
            }
        }
    }

    /// 다른 조각과 겹치지 않는 가장 가까운 자리로 옮긴다.
    private mutating func moveAside(_ id: Int) {
        let others = Set(pieces.filter { $0.id != id }.flatMap(\.cells))
        let origin = pieces[id].pivot
        let offsets = pieces[id].cells.map { $0 - origin }
        var best: (distance: Int, pivot: Cell)?
        for y in 0..<level.height {
            for x in 0..<level.width {
                let pivot = Cell(x, y)
                let fits = offsets.allSatisfy { offset in
                    let c = pivot + offset
                    return c.x >= 0 && c.y >= 0 && c.x < level.width && c.y < level.height && !others.contains(c)
                }
                guard fits else { continue }
                let distance = (x - origin.x) * (x - origin.x) + (y - origin.y) * (y - origin.y)
                if best == nil || distance < best!.distance { best = (distance, pivot) }
            }
        }
        if let best { pieces[id].pivot = best.pivot }
    }

    /// 모든 색을 정답 자리에 놓는다 (테스트·화면 미리보기용).
    mutating func solveAll() {
        for piece in pieces { place(piece.id, onto: solutionCells[piece.id]) }
    }
}
