import XCTest

/// App Store 제출용 스크린샷. 정해진 순서로 눌러 매번 같은 화면을 만든다.
/// store-screenshots 워크플로가 6.9" 시뮬레이터에서 이 클래스만 실행한다.
/// 언어는 TEST_RUNNER_STORE_LANG(ko/en)으로 고른다.
final class StoreScreenshots: XCTestCase {

    private var app: XCUIApplication!
    private let isEnglish = ProcessInfo.processInfo.environment["STORE_LANG"] == "en"

    /// 화면 문구 (한국어, 영어)
    private func t(_ ko: String, _ en: String) -> String { isEnglish ? en : ko }

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
        let language = isEnglish ? ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"] : ["-AppleLanguages", "(ko)", "-AppleLocale", "ko_KR"]
        app.launchArguments = language + ["-demoProgress", "YES", "-disableGameCenter", "YES", "-disableAds", "YES"]
        app.launch()
    }

    private func shot(_ name: String) {
        sleep(1)
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func tapButton(_ text: String) {
        let element = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
        XCTAssertTrue(element.waitForExistence(timeout: 5), "버튼 없음: \(text)")
        element.tap()
    }

    private func open(chapter: Int, level: Int) {
        tapButton(t("단계 선택", "Stages"))
        let row = app.buttons["chapter-\(chapter)"]
        XCTAssertTrue(app.buttons["chapter-1"].waitForExistence(timeout: 5))
        if !row.isHittable { app.swipeUp() }
        row.tap()
        let cell = app.buttons["level-\(level)"]
        XCTAssertTrue(cell.waitForExistence(timeout: 5))
        cell.tap()
        XCTAssertTrue(app.buttons["piece-0"].waitForExistence(timeout: 5))
    }

    func test1_Home() {
        XCTAssertTrue(app.staticTexts[t("대칭 퍼즐", "Symmetry Puzzle")].waitForExistence(timeout: 5))
        shot("1 홈")
    }

    func test2_ThreeColors() {
        open(chapter: 6, level: 501)
        tapButton(t("힌트", "Hint"))
        tapButton(t("힌트", "Hint"))
        tapButton(t("힌트", "Hint"))
        tapButton(t("힌트", "Hint"))
        shot("2 세 가지 색")
    }

    func test3_Solved() {
        open(chapter: 2, level: 101)
        for _ in 0..<4 { tapButton(t("힌트", "Hint")) }
        XCTAssertTrue(app.staticTexts[t("완성!", "Solved!")].waitForExistence(timeout: 5))
        shot("3 완성")
    }

    func test4_Master() {
        open(chapter: 12, level: 1101)
        shot("4 마스터")
    }

    func test5_Stages() {
        tapButton(t("단계 선택", "Stages"))
        XCTAssertTrue(app.buttons["chapter-1"].waitForExistence(timeout: 5))
        shot("5 단계 선택")
    }

    func test6_Survival() {
        tapButton(t("서바이벌", "Survival"))
        XCTAssertTrue(app.buttons["piece-0"].waitForExistence(timeout: 5))
        shot("6 서바이벌")
    }

    func test7_TimeAttack() {
        tapButton(t("타임어택", "Time Attack"))
        XCTAssertTrue(app.buttons["timeattack-1"].waitForExistence(timeout: 5))
        shot("7 타임어택")
    }

    /// 인앱 결제 심사용 — 스토어 스크린샷에는 쓰지 않는다
    func test8_RemoveAds() {
        let entry = app.buttons["removeAds"]
        XCTAssertTrue(entry.waitForExistence(timeout: 5))
        entry.tap()
        XCTAssertTrue(app.buttons["buyRemoveAds"].waitForExistence(timeout: 5))
        shot("8 광고 제거")
    }
}
