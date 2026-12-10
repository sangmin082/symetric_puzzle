import SwiftUI

/// 칸 묶음을 한 덩어리로 그리는 모양. 칸 사이를 메워 이어 붙이고, 바깥은 안쪽으로 조금 들여 조각끼리 구분되게 한다.
struct BlockShape: Shape {
    let cells: [Cell]
    let cellSize: CGFloat
    var inset: CGFloat = 3

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let set = Set(cells)
        let s = cellSize
        for c in cells {
            let x = CGFloat(c.x) * s, y = CGFloat(c.y) * s
            path.addRect(CGRect(x: x + inset, y: y + inset, width: s - 2 * inset, height: s - 2 * inset))
            let right = set.contains(Cell(c.x + 1, c.y)), down = set.contains(Cell(c.x, c.y + 1))
            if right {
                path.addRect(CGRect(x: x + s - inset, y: y + inset, width: 2 * inset, height: s - 2 * inset))
            }
            if down {
                path.addRect(CGRect(x: x + inset, y: y + s - inset, width: s - 2 * inset, height: 2 * inset))
            }
            if right && down && set.contains(Cell(c.x + 1, c.y + 1)) {
                path.addRect(CGRect(x: x + s - inset, y: y + s - inset, width: 2 * inset, height: 2 * inset))
            }
        }
        return path
    }
}

/// 조각(또는 완성 모양) 하나의 그림. 방향이 없는 무늬만 써서 돌리거나 뒤집어도 어색하지 않다.
struct BlockView: View {
    let cells: [Cell]           // 왼쪽 위가 (0, 0)인 칸들
    let cellSize: CGFloat
    let color: Color
    var isSelected = false
    var isSolved = false

    var body: some View {
        let inset = max(2, cellSize * 0.09)
        let shape = BlockShape(cells: cells, cellSize: cellSize, inset: inset)
        let round = StrokeStyle(lineWidth: inset * 1.2, lineJoin: .round)
        ZStack(alignment: .topLeading) {
            if isSelected {
                shape.stroke(Theme.text, style: StrokeStyle(lineWidth: inset * 1.2 + 4, lineJoin: .round))
            }
            shape.fill(color)
            shape.stroke(color, style: round)
            // 칸 사이의 가는 선 — 칸 수를 세기 쉽게
            Path { path in
                let set = Set(cells), s = cellSize
                for c in cells {
                    let x = CGFloat(c.x) * s, y = CGFloat(c.y) * s
                    if set.contains(Cell(c.x + 1, c.y)) {
                        path.move(to: CGPoint(x: x + s, y: y + inset))
                        path.addLine(to: CGPoint(x: x + s, y: y + s - inset))
                    }
                    if set.contains(Cell(c.x, c.y + 1)) {
                        path.move(to: CGPoint(x: x + inset, y: y + s))
                        path.addLine(to: CGPoint(x: x + s - inset, y: y + s))
                    }
                }
            }
            .stroke(Color.white.opacity(isSolved ? 0.6 : 0.32), lineWidth: 1)
        }
    }
}

/// 문제 판. 조각을 끌어 옮기고, 톡 눌러 돌린다.
struct BoardView: View {
    @Binding var puzzle: Puzzle
    @Binding var selected: Int?
    var isLocked = false
    /// 조각을 놓거나 돌린 직후에 불린다
    var onChange: () -> Void = {}

    @State private var dragID: Int? = nil
    @State private var dragOffset: CGSize = .zero

    private var level: Level { puzzle.level }

    var body: some View {
        GeometryReader { geo in
            let cs = geo.size.width / CGFloat(level.width)
            let status = puzzle.status
            ZStack(alignment: .topLeading) {
                grid(cs)
                silhouettes(cs)
                ForEach(puzzle.pieces) { piece in
                    pieceView(piece, cs: cs, isSolved: status[piece.color].isSolved)
                }
                overlapMarks(cs)
                axes(status, cs: cs)
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)
            .coordinateSpace(name: "board")
        }
        .aspectRatio(CGFloat(level.width) / CGFloat(level.height), contentMode: .fit)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("board")
    }

    // MARK: - 바탕

    private func grid(_ cs: CGFloat) -> some View {
        let w = CGFloat(level.width) * cs, h = CGFloat(level.height) * cs
        return ZStack {
            RoundedRectangle(cornerRadius: 6).fill(Theme.board)
            Path { path in
                for x in 1..<level.width {
                    path.move(to: CGPoint(x: CGFloat(x) * cs, y: 0))
                    path.addLine(to: CGPoint(x: CGFloat(x) * cs, y: h))
                }
                for y in 1..<level.height {
                    path.move(to: CGPoint(x: 0, y: CGFloat(y) * cs))
                    path.addLine(to: CGPoint(x: w, y: CGFloat(y) * cs))
                }
            }
            .stroke(Theme.gridLine, lineWidth: 1)
            RoundedRectangle(cornerRadius: 6).strokeBorder(Theme.hairline, lineWidth: 1)
        }
        .frame(width: w, height: h)
    }

    /// 힌트 1단계: 완성 모양의 윤곽
    private func silhouettes(_ cs: CGFloat) -> some View {
        ForEach(level.colors.indices, id: \.self) { color in
            if let cells = puzzle.silhouette(of: color) {
                let shape = BlockShape(cells: Array(cells), cellSize: cs, inset: 3)
                ZStack {
                    shape.fill(Theme.piece(color).opacity(0.16))
                    shape.stroke(Theme.piece(color).opacity(0.9), style: StrokeStyle(lineWidth: 2, lineJoin: .round, dash: [5, 4]))
                }
                .transition(.opacity)
                .allowsHitTesting(false)
            }
        }
    }

    // MARK: - 조각

    private func pieceView(_ piece: Piece, cs: CGFloat, isSolved: Bool) -> some View {
        // 모양은 기준 칸이 (0, 0)인 상대 좌표 → 왼쪽 위가 (0, 0)이 되게 옮겨 그리고, 기준 칸 가운데를 축으로 돌린다
        let b = Bounds(piece.shape) ?? Bounds([Cell(0, 0)])!
        let local = piece.shape.map { Cell($0.x - b.minX, $0.y - b.minY) }
        let anchor = UnitPoint(x: (CGFloat(-b.minX) + 0.5) / CGFloat(b.width),
                               y: (CGFloat(-b.minY) + 0.5) / CGFloat(b.height))
        let isDragging = dragID == piece.id
        let offset = isDragging ? dragOffset : .zero

        return BlockView(cells: local, cellSize: cs, color: Theme.piece(piece.color),
                         isSelected: selected == piece.id && !isLocked, isSolved: isSolved)
            .frame(width: CGFloat(b.width) * cs, height: CGFloat(b.height) * cs, alignment: .topLeading)
            .contentShape(BlockShape(cells: local, cellSize: cs, inset: 0))
            .rotationEffect(.degrees(Double(piece.turns) * 90), anchor: anchor)
            .scaleEffect(x: piece.mirrored ? -1 : 1, y: 1, anchor: anchor)
            .scaleEffect(isDragging ? 1.06 : 1, anchor: anchor)
            .shadow(color: .black.opacity(isDragging ? 0.2 : 0), radius: 8, y: 4)
            .offset(x: CGFloat(piece.pivot.x + b.minX) * cs + offset.width,
                    y: CGFloat(piece.pivot.y + b.minY) * cs + offset.height)
            .gesture(dragGesture(for: piece, cs: cs), including: isLocked ? .none : .all)
            .accessibilityElement()
            .accessibilityAddTraits(.isButton)
            .accessibilityIdentifier("piece-\(piece.id)")
            .accessibilityLabel(Text("조각 \(piece.id + 1)"))
            .accessibilityHint(Text("끌어서 옮기고, 두 번 눌러 돌립니다"))
            .accessibilityAction { rotate(piece.id) }
            .zIndex(isDragging ? 3 : selected == piece.id ? 2 : 1)
    }

    private func dragGesture(for piece: Piece, cs: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .named("board"))
            .onChanged { value in
                if dragID != piece.id {
                    dragID = piece.id
                    selected = piece.id
                }
                dragOffset = value.translation
            }
            .onEnded { value in
                let t = value.translation
                if abs(t.width) < 8 && abs(t.height) < 8 {
                    // 거의 움직이지 않았으면 누른 것으로 본다 → 돌리기
                    dragID = nil
                    dragOffset = .zero
                    rotate(piece.id)
                } else {
                    let delta = Cell(Int((t.width / cs).rounded()), Int((t.height / cs).rounded()))
                    withAnimation(.snappy(duration: 0.18)) {
                        puzzle.move(piece.id, by: delta)
                        dragID = nil
                        dragOffset = .zero
                    }
                    Haptics.drop()
                    onChange()
                }
            }
    }

    private func rotate(_ id: Int) {
        withAnimation(.snappy(duration: 0.22)) { puzzle.rotate(id) }
        Haptics.tap()
        onChange()
    }

    // MARK: - 표시

    /// 조각이 겹친 칸
    private func overlapMarks(_ cs: CGFloat) -> some View {
        let cells = dragID == nil ? Array(puzzle.overlaps) : []
        return ForEach(cells, id: \.self) { cell in
            RoundedRectangle(cornerRadius: 4)
                .fill(Theme.danger.opacity(0.35))
                .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(Theme.danger, lineWidth: 2.5))
                .frame(width: cs - 4, height: cs - 4)
                .offset(x: CGFloat(cell.x) * cs + 2, y: CGFloat(cell.y) * cs + 2)
                .allowsHitTesting(false)
        }
        .zIndex(5)
    }

    /// 완성된 색의 대칭축(점대칭은 가운데 점)
    private func axes(_ status: [ColorStatus], cs: CGFloat) -> some View {
        ForEach(status.indices, id: \.self) { color in
            if dragID == nil, let symmetry = status[color].symmetry, let b = status[color].bounds {
                AxisMark(symmetry: symmetry, bounds: b, cellSize: cs)
                    .transition(.opacity)
                    .allowsHitTesting(false)
            }
        }
        .zIndex(6)
    }
}

/// 대칭축을 나타내는 점선 (점대칭은 가운데 고리)
struct AxisMark: View {
    let symmetry: Symmetry
    let bounds: Bounds
    let cellSize: CGFloat

    var body: some View {
        let x0 = CGFloat(bounds.minX) * cellSize, x1 = CGFloat(bounds.maxX + 1) * cellSize
        let y0 = CGFloat(bounds.minY) * cellSize, y1 = CGFloat(bounds.maxY + 1) * cellSize
        let mx = (x0 + x1) / 2, my = (y0 + y1) / 2
        let over = cellSize * 0.22
        ZStack(alignment: .topLeading) {
            switch symmetry {
            case .vertical:
                line(from: CGPoint(x: mx, y: y0 - over), to: CGPoint(x: mx, y: y1 + over))
            case .horizontal:
                line(from: CGPoint(x: x0 - over, y: my), to: CGPoint(x: x1 + over, y: my))
            case .diagonal:
                line(from: CGPoint(x: x0 - over * 0.7, y: y0 - over * 0.7), to: CGPoint(x: x1 + over * 0.7, y: y1 + over * 0.7))
            case .antiDiagonal:
                line(from: CGPoint(x: x1 + over * 0.7, y: y0 - over * 0.7), to: CGPoint(x: x0 - over * 0.7, y: y1 + over * 0.7))
            case .point:
                let r = cellSize * 0.2
                Path { path in
                    path.addEllipse(in: CGRect(x: mx - r, y: my - r, width: 2 * r, height: 2 * r))
                }
                .stroke(Theme.text, lineWidth: 2)
                Path { path in
                    path.addEllipse(in: CGRect(x: mx - 2.5, y: my - 2.5, width: 5, height: 5))
                }
                .fill(Theme.text)
            }
        }
    }

    private func line(from: CGPoint, to: CGPoint) -> some View {
        Path { path in
            path.move(to: from)
            path.addLine(to: to)
        }
        .stroke(Theme.text, style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [5, 5]))
    }
}

/// 움직이지 않는 작은 그림 (놀이 방법·홈 화면 장식용)
struct FigureView: View {
    struct Part {
        let color: Int
        let cells: [Cell]
    }

    let parts: [Part]
    var cellSize: CGFloat = 22
    var symmetry: Symmetry?

    var body: some View {
        let all = parts.flatMap(\.cells)
        let b = Bounds(all) ?? Bounds([Cell(0, 0)])!
        ZStack(alignment: .topLeading) {
            ForEach(parts.indices, id: \.self) { i in
                BlockView(cells: parts[i].cells.map { Cell($0.x - b.minX, $0.y - b.minY) },
                          cellSize: cellSize, color: Theme.piece(parts[i].color), isSolved: symmetry != nil)
            }
            if let symmetry {
                AxisMark(symmetry: symmetry, bounds: Bounds(all.map { Cell($0.x - b.minX, $0.y - b.minY) }) ?? b, cellSize: cellSize)
            }
        }
        .frame(width: CGFloat(b.width) * cellSize, height: CGFloat(b.height) * cellSize, alignment: .topLeading)
        .accessibilityHidden(true)
    }
}
