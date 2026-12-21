import XCTest

final class CogflowUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-UITesting"]
        app.launch()
    }

    func testLaunchShowsTitleAndLevelSelect() {
        XCTAssertTrue(element("title-label").waitForExistence(timeout: 20) || element("level-row-1").waitForExistence(timeout: 20))
        XCTAssertTrue(element("level-row-1").waitForExistence(timeout: 8))
        XCTAssertTrue(app.staticTexts["Cogflow"].waitForExistence(timeout: 5) || element("title-label").exists)
    }

    func testEnterLevelAndToggleRunEdit() {
        enterFirstLevel()
        XCTAssertTrue(element("run-edit-switch").waitForExistence(timeout: 8))
        XCTAssertEqual(element("run-edit-switch").label, "RUN")
        element("run-edit-switch").tap()
        XCTAssertTrue(waitForLabel("run-edit-switch", "EDIT", timeout: 5))
        element("run-edit-switch").tap()
        XCTAssertTrue(waitForLabel("run-edit-switch", "RUN", timeout: 5))
    }

    func testOpenLevelSelectFromPlay() {
        enterFirstLevel()
        let levels = element("level-select-button")
        XCTAssertTrue(levels.waitForExistence(timeout: 8))
        levels.tap()
        XCTAssertTrue(element("level-row-2").waitForExistence(timeout: 5))
        let done = element("level-select-done")
        if done.waitForExistence(timeout: 3) {
            done.tap()
        }
        XCTAssertTrue(element("run-edit-switch").waitForExistence(timeout: 5))
    }

    func testAboutShowsBuildInfo() {
        enterFirstLevel()
        let about = element("about-button")
        XCTAssertTrue(about.waitForExistence(timeout: 8))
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
        XCTAssertTrue(element("run-edit-switch").exists)
    }

    private func enterFirstLevel() {
        let row = element("level-row-1")
        XCTAssertTrue(row.waitForExistence(timeout: 20))
        row.tap()
        XCTAssertTrue(element("run-edit-switch").waitForExistence(timeout: 8))
        XCTAssertTrue(element("title-label").waitForExistence(timeout: 5))
        XCTAssertEqual(element("title-label").label, "Cogflow")
    }

    private func waitForLabel(_ identifier: String, _ label: String, timeout: TimeInterval) -> Bool {
        let target = element(identifier)
        let predicate = NSPredicate(format: "label == %@", label)
        let exp = XCTNSPredicateExpectation(predicate: predicate, object: target)
        return XCTWaiter.wait(for: [exp], timeout: timeout) == .completed
    }

    private func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }
}
