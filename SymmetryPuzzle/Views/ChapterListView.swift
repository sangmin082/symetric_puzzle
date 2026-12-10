import SwiftUI

/// 화면 위쪽의 뒤로 가기 + 제목 줄 (내비게이션 바 대신 쓴다)
struct ScreenHeader<Trailing: View>: View {
    let title: Text
    var subtitle: Text?
    @ViewBuilder var trailing: () -> Trailing
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        HStack(spacing: 10) {
            IconButton(systemName: "chevron.left", label: "뒤로") { dismiss() }
            VStack(alignment: .leading, spacing: 1) {
                title
                    .font(.system(.title3, design: .rounded, weight: .bold))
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
                    .padding(.horizontal, 16)
                ScrollView {
                    VStack(spacing: 10) {
                        ForEach(0..<LevelStore.chapterCount, id: \.self) { chapter in
                            row(chapter)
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
        return HStack(spacing: 14) {
            Text(verbatim: "\(chapter + 1)")
                .font(.system(size: 22, weight: .heavy, design: .rounded))
                .foregroundStyle(unlocked ? Theme.background : Theme.textSoft)
                .frame(width: 46, height: 46)
                .background(RoundedRectangle(cornerRadius: 12).fill(unlocked ? Theme.piece(chapter) : Theme.board))

            VStack(alignment: .leading, spacing: 5) {
                Text(info.title)
                    .font(.system(.headline, design: .rounded))
                    .foregroundStyle(Theme.text)
                if unlocked {
                    Text(info.detail)
                        .font(.caption)
                        .foregroundStyle(Theme.textSoft)
                    ProgressView(value: Double(solved), total: Double(total))
                        .tint(Theme.gold)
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
                        .font(.system(.subheadline, design: .rounded, weight: .semibold))
                        .foregroundStyle(Theme.text)
                    HStack(spacing: 2) {
                        Image(systemName: "star.fill").font(.system(size: 10))
                        Text(verbatim: "\(store.progress.stars(inChapter: chapter))")
                            .font(.system(.caption, design: .rounded))
                    }
                    .foregroundStyle(Theme.gold)
                }
            } else {
                Image(systemName: "lock.fill")
                    .foregroundStyle(Theme.textSoft)
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 16).fill(Theme.panel))
        .opacity(unlocked ? 1 : 0.6)
        .contentShape(Rectangle())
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
                        .font(.system(.subheadline, design: .rounded, weight: .semibold))
                        .foregroundStyle(Theme.textSoft)
                }
                .padding(.horizontal, 16)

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
                        .font(.system(.headline, design: .rounded))
                        .foregroundStyle(Theme.text)
                        .minimumScaleFactor(0.6)
                        .lineLimit(1)
                    StarsView(count: stars, size: 9)
                }
                .frame(maxWidth: .infinity, minHeight: 58)
                .background(
                    RoundedRectangle(cornerRadius: 12)
                        .fill(Theme.panel)
                        .overlay(RoundedRectangle(cornerRadius: 12)
                            .strokeBorder(stars == 0 ? Theme.gold.opacity(0.9) : Color.clear, lineWidth: 1.5))
                )
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("level-\(index + 1)")
            .accessibilityLabel(Text("문제 \(index + 1)"))
        } else {
            Image(systemName: "lock.fill")
                .font(.system(size: 13))
                .foregroundStyle(Theme.textSoft.opacity(0.6))
                .frame(maxWidth: .infinity, minHeight: 58)
                .background(RoundedRectangle(cornerRadius: 12).fill(Theme.board))
                .accessibilityLabel(Text("잠긴 문제"))
        }
    }
}
