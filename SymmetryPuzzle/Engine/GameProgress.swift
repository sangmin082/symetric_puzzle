/// 문제별 별 개수와 잠금 규칙. 저장은 화면 쪽(ProgressStore)이 맡는다.
struct GameProgress: Equatable {
    /// 문제마다 받은 별 (0 = 아직 못 풂)
    private(set) var stars: [Int]

    /// 다음 챕터를 열려면 앞 챕터에서 풀어야 하는 문제 수
    static let solvesToUnlockChapter = 20
    /// 챕터 안에서 동시에 열려 있는 안 푼 문제 수 — 한 문제에 막혀도 다른 문제로 넘어갈 수 있다
    static let openFrontier = 3

    init(levelCount: Int = LevelStore.count) {
        stars = Array(repeating: 0, count: levelCount)
    }

    /// 숫자 한 글자가 한 문제인 문자열에서 복원한다 (문제 수가 달라져도 앞에서부터 맞춘다).
    init(encoded: String, levelCount: Int = LevelStore.count) {
        self.init(levelCount: levelCount)
        for (i, ch) in encoded.prefix(levelCount).enumerated() {
            stars[i] = min(max(ch.wholeNumberValue ?? 0, 0), 3)
        }
    }

    var encoded: String { stars.map(String.init).joined() }

    var solvedCount: Int { stars.filter { $0 > 0 }.count }
    var totalStars: Int { stars.reduce(0, +) }

    func solvedCount(inChapter chapter: Int) -> Int {
        LevelStore.range(ofChapter: chapter).filter { stars[$0] > 0 }.count
    }

    func stars(inChapter chapter: Int) -> Int {
        LevelStore.range(ofChapter: chapter).reduce(0) { $0 + stars[$1] }
    }

    func isChapterUnlocked(_ chapter: Int) -> Bool {
        chapter == 0 || solvedCount(inChapter: chapter - 1) >= GameProgress.solvesToUnlockChapter
    }

    func isUnlocked(_ index: Int) -> Bool {
        guard stars.indices.contains(index) else { return false }
        let chapter = LevelStore.chapter(of: index)
        guard isChapterUnlocked(chapter) else { return false }
        if stars[index] > 0 { return true }
        let unsolvedBefore = LevelStore.range(ofChapter: chapter).prefix { $0 < index }.filter { stars[$0] == 0 }.count
        return unsolvedBefore < GameProgress.openFrontier
    }

    /// 이어서 할 문제: 열려 있는 안 푼 문제 중 가장 앞의 것 (다 풀었으면 nil)
    var nextLevel: Int? {
        stars.indices.first { stars[$0] == 0 && isUnlocked($0) }
    }

    /// 이 문제 다음에 할 문제 (같은 규칙으로, 뒤쪽에서 먼저 찾는다)
    func nextLevel(after index: Int) -> Int? {
        stars.indices.first { $0 > index && stars[$0] == 0 && isUnlocked($0) } ?? nextLevel
    }

    /// 더 좋은 기록일 때만 바꾼다.
    mutating func record(level index: Int, stars earned: Int) {
        guard stars.indices.contains(index) else { return }
        stars[index] = max(stars[index], min(max(earned, 1), 3))
    }
}

/// 서바이벌: 제한 시간 안에 연달아 푼다. 풀 때마다 시간이 늘고, 시간이 다 되면 탈락.
enum Survival {
    static let startSeconds = 60

    /// 라운드(0부터)에 낼 문제. 두 라운드마다 한 챕터씩 어려워진다.
    static func levelIndex(round: Int, using rng: inout some RandomNumberGenerator) -> Int {
        let chapter = min(round / 2, LevelStore.chapterCount - 1)
        return LevelStore.range(ofChapter: chapter).randomElement(using: &rng) ?? 0
    }

    /// 한 문제를 풀면 더해 주는 시간(초) — 조각이 많을수록 많이 준다.
    static func bonusSeconds(for level: Level) -> Int {
        10 + level.pieceCount * 5
    }
}
