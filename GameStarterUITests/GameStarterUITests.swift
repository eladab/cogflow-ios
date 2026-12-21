import XCTest

final class GameStarterUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-UITesting"]
        app.launch()
    }

    func testLaunchShowsStartScoreAndBest() {
        XCTAssertTrue(element("start-button").waitForExistence(timeout: 20))
        let title = element("title-label")
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        XCTAssertEqual(title.label, "Orbit")
        XCTAssertTrue(element("score-label").exists)
        XCTAssertTrue(element("best-score-label").exists)
    }

    func testStartPauseResumeAndRestart() {
        let start = element("start-button")
        XCTAssertTrue(start.waitForExistence(timeout: 20))
        start.tap()

        let pause = element("pause-button")
        XCTAssertTrue(pause.waitForExistence(timeout: 5))
        XCTAssertTrue(element("score-label").exists)
        pause.tap()

        let resume = element("resume-button")
        XCTAssertTrue(resume.waitForExistence(timeout: 5))
        XCTAssertTrue(element("restart-button").waitForExistence(timeout: 5))
        XCTAssertEqual(element("paused-label").label, "Paused")

        resume.tap()
        XCTAssertTrue(pause.waitForExistence(timeout: 5))
        XCTAssertFalse(element("resume-button").exists)

        pause.tap()
        let restart = element("restart-button")
        XCTAssertTrue(restart.waitForExistence(timeout: 5))
        restart.tap()

        XCTAssertTrue(pause.waitForExistence(timeout: 5))
        XCTAssertFalse(element("resume-button").exists)
        XCTAssertFalse(element("start-button").exists)
    }

    func testAboutShowsBuildInfo() {
        let about = element("about-button")
        XCTAssertTrue(about.waitForExistence(timeout: 20))
        about.tap()

        let version = element("about-version")
        let build = element("about-build")
        let bundleID = element("about-bundle-id")
        XCTAssertTrue(version.waitForExistence(timeout: 5))
        XCTAssertFalse(version.label.isEmpty)
        XCTAssertTrue(build.waitForExistence(timeout: 5))
        XCTAssertFalse(build.label.isEmpty)
        XCTAssertTrue(bundleID.waitForExistence(timeout: 5))
        XCTAssertTrue(bundleID.label.contains("."))

        let done = app.buttons.matching(identifier: "about-done")
        XCTAssertTrue(done.firstMatch.waitForExistence(timeout: 5))
        let hittableDone = done.allElementsBoundByIndex.first(where: \.isHittable) ?? done.firstMatch
        hittableDone.tap()

        let dismissed = NSPredicate(format: "exists == false")
        expectation(for: dismissed, evaluatedWith: version)
        waitForExpectations(timeout: 5)
        XCTAssertTrue(element("start-button").exists)
    }

    private func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }
}