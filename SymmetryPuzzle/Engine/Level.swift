/// 문제 하나. `LevelData.raw`의 한 줄을 풀어 만든다.
struct Level: Equatable {
    struct PieceSpec: Equatable {
        var start: [Cell]       // 처음 놓인 칸
        var solution: [Cell]    // 정답 배치에서의 칸 (힌트·검증용)
    }

    struct ColorSpec: Equatable {
        var goal: Goal
        var pieces: [PieceSpec]
    }

    var width: Int
    var height: Int
    var allowsFlip: Bool
    var colors: [ColorSpec]

    var pieceCount: Int { colors.reduce(0) { $0 + $1.pieces.count } }

    /// "가로,세로,뒤집기|색|색…" 형식을 읽는다. 형식이 틀리면 nil.
    init?(line: Substring) {
        let parts = line.split(separator: "|")
        guard parts.count >= 2 else { return nil }
        let header = parts[0].split(separator: ",").compactMap { Int($0) }
        guard header.count == 3, header[0] > 0, header[1] > 0 else { return nil }
        width = header[0]
        height = header[1]
        allowsFlip = header[2] == 1
        colors = []
        for part in parts.dropFirst() {
            guard let first = part.first, let goal = Goal(rawValue: first) else { return nil }
            var pieces: [PieceSpec] = []
            for piece in part.dropFirst().split(separator: "/") {
                let halves = piece.split(separator: "=")
                guard halves.count == 2,
                      let start = Level.cells(halves[0]), let solution = Level.cells(halves[1]),
                      !start.isEmpty, start.count == solution.count else { return nil }
                pieces.append(PieceSpec(start: start, solution: solution))
            }
            guard !pieces.isEmpty else { return nil }
            colors.append(ColorSpec(goal: goal, pieces: pieces))
        }
    }

    /// 36진수 두 글자(x, y)가 이어진 문자열 → 칸 목록
    private static func cells(_ text: Substring) -> [Cell]? {
        let digits = text.compactMap { $0.hexDigitValue ?? base36($0) }
        guard digits.count == text.count, digits.count % 2 == 0 else { return nil }
        return stride(from: 0, to: digits.count, by: 2).map { Cell(digits[$0], digits[$0 + 1]) }
    }

    private static func base36(_ c: Character) -> Int? {
        guard let ascii = c.asciiValue, ascii >= 103, ascii <= 122 else { return nil }  // g...z
        return Int(ascii) - 87
    }
}

/// 전체 문제 목록과 챕터 구성
enum LevelStore {
    static let all: [Level] = LevelData.raw.split(separator: "\n").compactMap { Level(line: $0) }

    static let perChapter = LevelData.perChapter
    static var count: Int { all.count }
    static var chapterCount: Int { (count + perChapter - 1) / perChapter }

    static func chapter(of index: Int) -> Int { index / perChapter }
    static func range(ofChapter chapter: Int) -> Range<Int> {
        let start = chapter * perChapter
        return start..<min(start + perChapter, count)
    }
}
