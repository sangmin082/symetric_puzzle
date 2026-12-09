import SwiftUI

/// 목표 표시 한 칸: 색, 만들어야 하는 대칭의 종류, 완성 여부
struct GoalChip: View {
    let color: Int
    let status: ColorStatus

    var body: some View {
        HStack(spacing: 7) {
            RoundedRectangle(cornerRadius: 4)
                .fill(Theme.piece(color))
                .frame(width: 16, height: 16)
            GoalIcon(goal: status.goal)
                .frame(width: 22, height: 16)
            Image(systemName: status.isSolved ? "checkmark.circle.fill" : "circle")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(status.isSolved ? Theme.gold : Theme.textSoft.opacity(0.5))
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(
            Capsule().fill(Theme.panel)
                .overlay(Capsule().strokeBorder(status.isSolved ? Theme.gold.opacity(0.8) : Theme.hairline, lineWidth: 1))
        )
        .accessibilityElement(children: .ignore)
        .accessibilityIdentifier("goal-\(color)")
        .accessibilityLabel(label)
        .accessibilityValue(status.isSolved ? Text("완성") : Text("미완성"))
    }

    private var label: Text {
        status.goal == .mirror ? Text("거울 대칭") : Text("점대칭")
    }
}

/// 대칭 종류 아이콘. 거울 대칭은 점선을 사이에 둔 두 세모, 점대칭은 가운데 점을 두고 마주 본 두 세모.
struct GoalIcon: View {
    let goal: Goal
    var color: Color = Theme.text

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            switch goal {
            case .mirror:
                Path { path in
                    path.move(to: CGPoint(x: w * 0.38, y: 0))
                    path.addLine(to: CGPoint(x: w * 0.38, y: h))
                    path.addLine(to: CGPoint(x: 0, y: h))
                    path.closeSubpath()
                    path.move(to: CGPoint(x: w * 0.62, y: 0))
                    path.addLine(to: CGPoint(x: w * 0.62, y: h))
                    path.addLine(to: CGPoint(x: w, y: h))
                    path.closeSubpath()
                }
                .fill(color)
                Path { path in
                    path.move(to: CGPoint(x: w / 2, y: -2))
                    path.addLine(to: CGPoint(x: w / 2, y: h + 2))
                }
                .stroke(color, style: StrokeStyle(lineWidth: 1.5, dash: [2.5, 2]))
            case .point:
                Path { path in
                    path.move(to: CGPoint(x: w * 0.40, y: 0))
                    path.addLine(to: CGPoint(x: w * 0.40, y: h))
                    path.addLine(to: CGPoint(x: 0, y: h))
                    path.closeSubpath()
                    path.move(to: CGPoint(x: w * 0.60, y: h))
                    path.addLine(to: CGPoint(x: w * 0.60, y: 0))
                    path.addLine(to: CGPoint(x: w, y: 0))
                    path.closeSubpath()
                }
                .fill(color)
                Path { path in
                    path.addEllipse(in: CGRect(x: w / 2 - 2, y: h / 2 - 2, width: 4, height: 4))
                }
                .fill(Theme.gold)
            }
        }
    }
}

/// 판과 그 위아래의 목표 표시·조작 버튼. 단계 문제와 서바이벌이 함께 쓴다.
struct PlayArea: View {
    @Binding var puzzle: Puzzle
    var isLocked = false
    var onChange: () -> Void = {}

    @State private var selected: Int? = nil

    var body: some View {
        let status = puzzle.status
        VStack(spacing: 14) {
            HStack(spacing: 8) {
                ForEach(status.indices, id: \.self) { color in
                    GoalChip(color: color, status: status[color])
                }
            }
            .animation(.snappy(duration: 0.2), value: status)

            BoardView(puzzle: $puzzle, selected: $selected, isLocked: isLocked, onChange: onChange)
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            controls
        }
        .onChange(of: puzzle.level) { selected = nil }
    }

    private var controls: some View {
        HStack(spacing: 12) {
            controlButton("돌리기", systemName: "rotate.right") {
                guard let id = selected else { return }
                withAnimation(.snappy(duration: 0.22)) { puzzle.rotate(id) }
                Haptics.tap()
                onChange()
            }
            if puzzle.level.allowsFlip {
                controlButton("뒤집기", systemName: "arrow.left.arrow.right") {
                    guard let id = selected else { return }
                    withAnimation(.snappy(duration: 0.22)) { puzzle.flip(id) }
                    Haptics.tap()
                    onChange()
                }
            }
        }
        .disabled(selected == nil || isLocked)
        .opacity(selected == nil || isLocked ? 0.45 : 1)
    }

    private func controlButton(_ title: LocalizedStringKey, systemName: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: systemName)
                .font(.system(.subheadline, design: .rounded, weight: .semibold))
                .foregroundStyle(Theme.text)
                .padding(.vertical, 12)
                .frame(maxWidth: .infinity)
                .background(RoundedRectangle(cornerRadius: 12).fill(Theme.panel))
        }
    }
}
