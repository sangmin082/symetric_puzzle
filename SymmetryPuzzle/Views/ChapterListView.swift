import SwiftUI

/// 화면 위쪽의 뒤로 가기 + 제목 줄 (내비게이션 바 대신 쓴다)
struct ScreenHeader<Trailing: View>: View {
    let title: Text
    var subtitle: Text?
    @ViewBuilder var trailing: () -> Trailing
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        HStack(spacing: 4) {
            IconButton(systemName: "chevron.left", label: "뒤로") { dismiss() }
            VStack(alignment: .leading, spacing: 1) {
                title
                    .font(.system(.headline))
                    .foregroundStyle(Theme.text)
                if let subtitle {
                    subtitle
                        .font(.caption)
                        .foregroundStyle(Theme.textSoft)
                }
            }
            Spacer()
            trailing()
        }
        .padding(.top, 6)
    }
}

extension ScreenHeader where Trailing == EmptyView {
    init(title: Text, subtitle: Text? = nil) {
        self.init(title: title, subtitle: subtitle) { EmptyView() }
    }
}

/// 단계 목록
struct ChapterListView: View {
    @EnvironmentObject private var store: ProgressStore

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            VStack(spacing: 12) {
                ScreenHeader(title: Text("단계 선택"))
                    .padding(.horizontal, 12)
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(0..<LevelStore.chapterCount, id: \.self) { chapter in
                            row(chapter)
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 24)
                }
            }
        }
        .toolbar(.hidden, for: .navigationBar)
    }

    @ViewBuilder
    private func row(_ chapter: Int) -> some View {
        let unlocked = store.progress.isChapterUnlocked(chapter)
        if unlocked {
            NavigationLink {
                LevelGridView(chapter: chapter)
            } label: {
                card(chapter, unlocked: true)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("chapter-\(chapter + 1)")
        } else {
            card(chapter, unlocked: false)
        }
    }

    private func card(_ chapter: Int, unlocked: Bool) -> some View {
        let info = ChapterInfo.of(chapter)
        let total = LevelStore.range(ofChapter: chapter).count
        let solved = store.progress.solvedCount(inChapter: chapter)
        return HStack(alignment: .firstTextBaseline, spacing: 10) {
            RowNumber(number: chapter + 1)

            VStack(alignment: .leading, spacing: 5) {
                Text(info.title)
                    .font(.system(.body, weight: .semibold))
                    .foregroundStyle(Theme.text)
                if unlocked {
                    Text(info.detail)
                        .font(.caption)
                        .foregroundStyle(Theme.textSoft)
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Rectangle().fill(Theme.hairline)
                            Rectangle().fill(Theme.accent).frame(width: geo.size.width * CGFloat(solved) / CGFloat(max(total, 1)))
                        }
                    }
                    .frame(height: 2)
                    .padding(.top, 3)
                } else {
                    Text("앞 단계에서 \(GameProgress.solvesToUnlockChapter)문제를 풀면 열립니다")
                        .font(.caption)
                        .foregroundStyle(Theme.textSoft)
                }
            }

            Spacer(minLength: 0)

            if unlocked {
                VStack(alignment: .trailing, spacing: 4) {
                    Text(verbatim: "\(solved)/\(total)")
                        .font(.system(.subheadline, weight: .medium).monospacedDigit())
                        .foregroundStyle(Theme.text)
                    HStack(spacing: 2) {
                        Image(systemName: "star.fill").font(.system(size: 10))
                        Text(verbatim: "\(store.progress.stars(inChapter: chapter))")
                            .font(.system(.caption))
                    }
                    .foregroundStyle(Theme.textSoft)
                }
            } else {
                Image(systemName: "lock")
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.textSoft)
            }
        }
        .padding(.vertical, 15)
        .opacity(unlocked ? 1 : 0.45)
        .contentShape(Rectangle())
        .modifier(RowDivider())
    }
}

/// 한 단계의 문제 목록
struct LevelGridView: View {
    let chapter: Int
    @EnvironmentObject private var store: ProgressStore

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 5)

    var body: some View {
        let info = ChapterInfo.of(chapter)
        ZStack {
            Theme.background.ignoresSafeArea()
            VStack(spacing: 12) {
                ScreenHeader(title: Text(info.title), subtitle: Text(info.detail)) {
                    Text("\(chapter + 1)단계")
                        .font(.system(.subheadline))
                        .foregroundStyle(Theme.textSoft)
                }
                .padding(.horizontal, 12)

                ScrollView {
                    LazyVGrid(columns: columns, spacing: 8) {
                        ForEach(LevelStore.range(ofChapter: chapter), id: \.self) { index in
                            cell(index)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 24)
                }
            }
        }
        .toolbar(.hidden, for: .navigationBar)
    }

    @ViewBuilder
    private func cell(_ index: Int) -> some View {
        let stars = store.progress.stars[index]
        if store.progress.isUnlocked(index) {
            NavigationLink {
                GameScreen(levelIndex: index)
            } label: {
                VStack(spacing: 5) {
                    Text(verbatim: "\(index + 1)")
                        .font(.system(.callout, weight: .medium).monospacedDigit())
                        .foregroundStyle(Theme.text)
                        .minimumScaleFactor(0.6)
                        .lineLimit(1)
                    StarsView(count: stars, size: 9)
                }
                .frame(maxWidth: .infinity, minHeight: 58)
                .background(
                    RoundedRectangle(cornerRadius: 8)
                        .fill(stars == 0 ? Theme.panel : Color.clear)
                        .overlay(RoundedRectangle(cornerRadius: 8)
                            .strokeBorder(stars == 0 ? Theme.accent : Theme.hairline, lineWidth: 1))
                )
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("level-\(index + 1)")
            .accessibilityLabel(Text("문제 \(index + 1)"))
        } else {
            Image(systemName: "lock")
                .font(.system(size: 12))
                .foregroundStyle(Theme.text.opacity(0.25))
                .frame(maxWidth: .infinity, minHeight: 58)
                .accessibilityLabel(Text("잠긴 문제"))
        }
    }
}
