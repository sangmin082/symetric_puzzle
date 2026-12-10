import SwiftUI

/// 놀이 방법 한 장
struct HowToPlayView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 26) {
                    HStack {
                        Text("놀이 방법")
                            .font(.system(.title2, design: .rounded, weight: .heavy))
                            .foregroundStyle(Theme.text)
                        Spacer()
                        Button("닫기") { dismiss() }
                            .foregroundStyle(Theme.gold)
                    }
                    .padding(.top, 24)

                    section("같은 색 조각을 모두 붙여, 대칭인 모양 하나를 만드세요.") {
                        HStack(spacing: 16) {
                            FigureView(parts: [
                                .init(color: 0, cells: [Cell(0, 0), Cell(0, 1), Cell(1, 1)]),
                                .init(color: 0, cells: [Cell(3, 0), Cell(3, 1), Cell(4, 0)]),
                            ])
                            Image(systemName: "arrow.right").foregroundStyle(Theme.textSoft)
                            FigureView(parts: [
                                .init(color: 0, cells: [Cell(0, 0), Cell(0, 1), Cell(1, 1)]),
                                .init(color: 0, cells: [Cell(3, 0), Cell(3, 1), Cell(2, 1)]),
                            ], symmetry: .vertical)
                        }
                    }

                    section("조각은 끌어서 옮기고, 톡 누르면 돌아갑니다. '뒤집기'가 있는 단계에서는 조각을 고른 뒤 뒤집을 수도 있습니다.") {
                        EmptyView()
                    }

                    section("색이 여러 개면 색마다 따로 대칭을 만듭니다. 모든 색을 완성하면 통과!") {
                        FigureView(parts: [
                            .init(color: 1, cells: [Cell(0, 0), Cell(1, 0), Cell(2, 0)]),
                            .init(color: 1, cells: [Cell(1, 1)]),
                            .init(color: 2, cells: [Cell(4, 0), Cell(4, 1)]),
                            .init(color: 2, cells: [Cell(5, 0), Cell(5, 1)]),
                        ])
                    }

                    section("위쪽 표시가 색마다의 목표입니다.") {
                        VStack(alignment: .leading, spacing: 14) {
                            goalRow(.mirror, "거울 대칭 — 반으로 접으면 딱 포개지는 모양. 축은 가로·세로·대각선 모두 됩니다.") {
                                FigureView(parts: [
                                    .init(color: 3, cells: [Cell(0, 0), Cell(1, 0), Cell(2, 0), Cell(1, 1)]),
                                ], cellSize: 18, symmetry: .vertical)
                            }
                            goalRow(.point, "점대칭 — 반 바퀴 돌려도 똑같은 모양.") {
                                FigureView(parts: [
                                    .init(color: 1, cells: [Cell(1, 0), Cell(2, 0), Cell(0, 1), Cell(1, 1)]),
                                ], cellSize: 18, symmetry: .point)
                            }
                        }
                    }

                    section("막히면 전구를 누르세요. 처음엔 완성 모양을 점선으로 보여 주고, 한 번 더 누르면 조각을 맞춰 줍니다. 힌트를 쓰면 별이 줄어듭니다.") {
                        EmptyView()
                    }

                    section("타임어택은 한 단계에서 뽑은 열 문제를 힌트 없이 푸는 데 걸린 시간을 잽니다. Game Center에 로그인하면 기록이 순위표에 올라갑니다.") {
                        EmptyView()
                    }

                    section("서바이벌은 시간 싸움입니다. 풀 때마다 시간이 늘어나고, 시간이 다 되면 탈락합니다.") {
                        EmptyView()
                    }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 32)
            }
        }
        .presentationDetents([.large])
        .preferredColorScheme(.dark)
    }

    private func section<Figure: View>(_ text: LocalizedStringKey, @ViewBuilder figure: () -> Figure) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(text)
                .font(.callout)
                .foregroundStyle(Theme.text)
                .fixedSize(horizontal: false, vertical: true)
            figure()
        }
    }

    private func goalRow<Figure: View>(_ goal: Goal, _ text: LocalizedStringKey, @ViewBuilder figure: () -> Figure) -> some View {
        HStack(alignment: .center, spacing: 12) {
            GoalIcon(goal: goal)
                .frame(width: 26, height: 18)
                .padding(8)
                .background(Capsule().fill(Theme.panel))
            Text(text)
                .font(.footnote)
                .foregroundStyle(Theme.textSoft)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            figure()
        }
    }
}
