import SwiftUI

/// 앱 전역 팔레트 — 종이 같은 밝은 바탕에 먹색 글자, 색은 조각에만 쓴다. 밝은 톤 하나로 고정한다.
enum Theme {
    static let background = Color(red: 0.957, green: 0.949, blue: 0.925)
    static let panel = Color.white
    static let board = Color(red: 0.984, green: 0.980, blue: 0.965)
    static let text = Color(red: 0.106, green: 0.102, blue: 0.090)
    static let textSoft = text.opacity(0.55)
    static let hairline = text.opacity(0.12)
    static let gridLine = text.opacity(0.06)
    /// 강조도 먹색 하나 — 버튼, 별, 완성 표시
    static let accent = text
    static let danger = Color(red: 0.84, green: 0.22, blue: 0.20)

    /// 조각 색 (색각 이상에도 구분되도록 빨강·파랑·노랑·보라)
    static let pieceColors: [Color] = [
        Color(red: 0.90, green: 0.35, blue: 0.27),
        Color(red: 0.24, green: 0.47, blue: 0.87),
        Color(red: 0.95, green: 0.72, blue: 0.20),
        Color(red: 0.52, green: 0.40, blue: 0.80),
    ]

    static func piece(_ index: Int) -> Color { pieceColors[index % pieceColors.count] }
}

/// 큰 버튼: 채운 것(주 동작)과 테두리만 있는 것
struct PrimaryButtonStyle: ButtonStyle {
    var filled = true

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.body, weight: .semibold))
            .padding(.vertical, 15)
            .padding(.horizontal, 18)
            .frame(maxWidth: .infinity)
            .foregroundStyle(filled ? Theme.background : Theme.text)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(filled ? Theme.accent : Color.clear)
                    .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(filled ? Color.clear : Theme.hairline, lineWidth: 1))
            )
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}

/// 화면 위쪽의 아이콘 버튼 (바탕 없이 아이콘만)
struct IconButton: View {
    let systemName: String
    let label: LocalizedStringKey
    var tint: Color = Theme.text
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(tint)
                .frame(width: 40, height: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(label)
    }
}

/// 목록 줄 앞에 붙는 두 자리 번호
struct RowNumber: View {
    let number: Int

    var body: some View {
        Text(verbatim: String(format: "%02d", number))
            .font(.system(size: 15, weight: .medium).monospacedDigit())
            .foregroundStyle(Theme.textSoft)
            .frame(width: 30, alignment: .leading)
    }
}

/// 목록 줄 아래의 가는 선
struct RowDivider: ViewModifier {
    func body(content: Content) -> some View {
        content.overlay(alignment: .bottom) { Rectangle().fill(Theme.hairline).frame(height: 1) }
    }
}

/// 별 세 개 (받은 만큼 채움)
struct StarsView: View {
    let count: Int
    var size: CGFloat = 12

    var body: some View {
        HStack(spacing: size * 0.15) {
            ForEach(0..<3, id: \.self) { i in
                Image(systemName: "star.fill")
                    .font(.system(size: size))
                    .foregroundStyle(i < count ? Theme.accent : Theme.text.opacity(0.18))
            }
        }
        .accessibilityHidden(true)
    }
}

/// 단계(챕터)마다의 이름과 안내 문구. 엔진은 화면·현지화와 분리되어 있어 여기서 붙인다.
struct ChapterInfo {
    let title: LocalizedStringKey
    let detail: LocalizedStringKey
    let tip: LocalizedStringKey

    static let all: [ChapterInfo] = [
        ChapterInfo(title: "첫걸음", detail: "두 조각을 붙여 대칭 만들기",
                    tip: "같은 색 조각을 끌어다 붙여 대칭인 모양을 만드세요. 조각을 톡 누르면 돌아갑니다."),
        ChapterInfo(title: "두 가지 색", detail: "색마다 따로 대칭 만들기",
                    tip: "색마다 대칭인 모양을 하나씩 만드세요. 다른 색끼리는 닿아도 괜찮습니다."),
        ChapterInfo(title: "세 조각", detail: "조각 셋으로 모양 하나",
                    tip: "세 조각을 모두 써서 대칭인 모양 하나를 만드세요."),
        ChapterInfo(title: "대각선", detail: "비스듬히 누운 대칭축",
                    tip: "대칭축이 대각선일 수도 있습니다."),
        ChapterInfo(title: "뒤집기", detail: "거울에 비친 조각",
                    tip: "조각을 고르고 '뒤집기'를 누르면 좌우가 바뀝니다."),
        ChapterInfo(title: "세 가지 색", detail: "세 색을 한 판에",
                    tip: "세 색이 모두 대칭이 되어야 합니다."),
        ChapterInfo(title: "점대칭", detail: "반 바퀴 돌려도 같은 모양",
                    tip: "이번에는 점대칭! 반 바퀴 돌려도 똑같은 모양을 만드세요."),
        ChapterInfo(title: "섞인 조건", detail: "거울 대칭과 점대칭이 함께",
                    tip: "색마다 목표가 다릅니다. 위쪽 표시를 확인하세요."),
        ChapterInfo(title: "네 조각", detail: "조각 넷으로 모양 하나",
                    tip: "네 조각을 모두 써야 합니다."),
        ChapterInfo(title: "네 가지 색", detail: "네 색을 한 판에",
                    tip: "네 색이 모두 대칭이 되어야 합니다."),
        ChapterInfo(title: "고수", detail: "세 색, 세 조각씩",
                    tip: "큰 조각부터 자리를 잡아 보세요."),
        ChapterInfo(title: "마스터", detail: "모든 것을 한 판에",
                    tip: "마지막 단계입니다. 행운을 빕니다!"),
    ]

    static func of(_ chapter: Int) -> ChapterInfo { all[min(max(chapter, 0), all.count - 1)] }
}
