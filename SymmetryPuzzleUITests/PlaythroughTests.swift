import XCTest

/// 시뮬레이터에서 실제로 앱을 눌러 보며 주요 흐름을 확인하고 스크린샷을 남긴다.
/// 스크린샷은 xcresult 첨부로 저장되어 ui-tests 워크플로가 아티팩트로 올린다.
final class PlaythroughTests: XCTestCase {

    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
    }

    // MARK: - 도우미

    private func launch(_ extra: [String] = ["-resetProgress", "YES"]) {
        app.launchArguments = ["-AppleLanguages", "(ko)", "-AppleLocale", "ko_KR", "-disableGameCenter", "YES", "-disableAds", "YES"] + extra
        app.launch()
    }

    private func shot(_ name: String) {
        usleep(600_000)   // 애니메이션이 끝난 뒤 찍는다
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func tapButton(_ text: String, file: StaticString = #filePath, line: UInt = #line) {
        let element = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
        XCTAssertTrue(element.waitForExistence(timeout: 5), "버튼 없음: \(text)", file: file, line: line)
        element.tap()
    }

    private func piece(_ id: Int) -> XCUIElement { app.buttons["piece-\(id)"] }

    /// 1번 문제(세로 막대 둘)를 끌어서 푼다: 둘째 막대를 첫째 막대 바로 오른쪽에 붙인다.
    private func solveFirstLevelByDragging() {
        let a = piece(0), b = piece(1)
        XCTAssertTrue(a.waitForExistence(timeout: 5))
        XCTAssertTrue(b.exists)
        let cell = a.frame.width
        let from = b.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let to = a.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).withOffset(CGVector(dx: cell, dy: 0))
        from.press(forDuration: 0.15, thenDragTo: to)
    }

    // MARK: - 시나리오

    func test1_Home() {
        launch()
        XCTAssertTrue(app.staticTexts["대칭 퍼즐"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["continue"].exists)
        shot("01 홈")

        tapButton("놀이 방법")
        XCTAssertTrue(app.staticTexts["놀이 방법"].waitForExistence(timeout: 5))
        shot("02 놀이 방법")
    }

    func test2_SolveByDragging() {
        launch()
        app.buttons["continue"].tap()
        XCTAssertTrue(app.staticTexts["문제 1"].waitForExistence(timeout: 5))
        shot("03 1번 시작")

        solveFirstLevelByDragging()
        XCTAssertTrue(app.staticTexts["완성!"].waitForExistence(timeout: 5), "끌어서 붙였는데 완성되지 않음")
        shot("04 1번 완성")

        tapButton("다음 문제")
        XCTAssertTrue(app.staticTexts["문제 2"].waitForExistence(timeout: 5))
        shot("05 2번")

        // 진행 상황이 저장되어 홈과 목록에 반영된다
        tapButton("뒤로")
        tapButton("단계 선택")
        XCTAssertTrue(app.buttons["chapter-1"].waitForExistence(timeout: 5))
        shot("06 단계 목록")
        app.buttons["chapter-1"].tap()
        XCTAssertTrue(app.buttons["level-4"].waitForExistence(timeout: 5), "한 문제를 풀면 4번까지 열린다")
        XCTAssertFalse(app.buttons["level-5"].exists)
        shot("07 문제 목록")
    }

    func test3_TapRotates() {
        launch()
        app.buttons["continue"].tap()
        let a = piece(0)
        XCTAssertTrue(a.waitForExistence(timeout: 5))
        let before = a.frame
        XCTAssertGreaterThan(before.height, before.width * 2, "1번의 조각은 세로 막대")
        a.tap()
        usleep(500_000)
        let after = a.frame
        XCTAssertGreaterThan(after.width, after.height * 2, "누르면 돌아서 가로 막대가 된다")
        shot("08 돌린 조각")
    }

    func test4_HintsSolve() {
        launch()
        app.buttons["continue"].tap()
        XCTAssertTrue(piece(0).waitForExistence(timeout: 5))
        tapButton("힌트")
        shot("09 힌트 1 완성 모양")
        XCTAssertFalse(app.staticTexts["완성!"].exists)
        tapButton("힌트")
        XCTAssertTrue(app.staticTexts["완성!"].waitForExistence(timeout: 5))
        shot("10 힌트 2 맞춰 줌")
        tapButton("다시 풀기")
        XCTAssertFalse(app.staticTexts["완성!"].waitForExistence(timeout: 1))
    }

    func test5_LaterStages() {
        launch(["-demoProgress", "YES"])
        tapButton("단계 선택")
        XCTAssertTrue(app.buttons["chapter-12"].waitForExistence(timeout: 5))
        shot("11 열린 단계들")

        app.buttons["chapter-5"].tap()
        app.buttons["level-401"].tap()
        XCTAssertTrue(piece(0).waitForExistence(timeout: 5))
        piece(0).tap()
        tapButton("뒤집기")
        shot("12 뒤집기 단계")
        tapButton("뒤로")
        tapButton("뒤로")

        app.swipeUp()
        app.buttons["chapter-12"].tap()
        app.buttons["level-1101"].tap()
        XCTAssertTrue(piece(0).waitForExistence(timeout: 5))
        shot("13 마스터 단계")
        for _ in 0..<8 { tapButton("힌트") }
        XCTAssertTrue(app.staticTexts["완성!"].waitForExistence(timeout: 5), "힌트만으로 마지막 단계도 풀린다")
        shot("14 마스터 완성")
    }

    func test6_Survival() {
        launch()
        tapButton("서바이벌")
        XCTAssertTrue(app.staticTexts["timer"].waitForExistence(timeout: 5))
        XCTAssertTrue(piece(0).waitForExistence(timeout: 5))
        shot("15 서바이벌")
        let first = app.staticTexts["timer"].label
        sleep(3)
        XCTAssertNotEqual(app.staticTexts["timer"].label, first, "시간이 흐른다")
    }

    func test7_TimeAttack() {
        launch()
        tapButton("타임어택")
        XCTAssertTrue(app.buttons["timeattack-1"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["timeattack-2"].exists, "잠긴 단계는 열 수 없다")
        shot("16 타임어택 목록")
        app.buttons["timeattack-1"].tap()
        XCTAssertTrue(piece(0).waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["타임어택 1 / 10"].waitForExistence(timeout: 5))
        shot("17 타임어택")
    }

    func test8_LeaderboardWithoutGameCenter() {
        launch()
        app.buttons["leaderboards"].tap()
        XCTAssertTrue(app.alerts.firstMatch.waitForExistence(timeout: 5), "Game Center를 쓸 수 없으면 안내를 띄운다")
        shot("18 순위표 안내")
        app.alerts.firstMatch.buttons.firstMatch.tap()
    }
}
