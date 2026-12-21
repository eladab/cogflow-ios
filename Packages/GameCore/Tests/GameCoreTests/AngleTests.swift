import XCTest
@testable import GameCore

final class AngleTests: XCTestCase {
    func testWrapFoldsIntoASingleTurn() {
        XCTAssertEqual(Angle.wrap(0), 0, accuracy: 1e-12)
        XCTAssertEqual(Angle.wrap(Angle.tau), 0, accuracy: 1e-9)
        XCTAssertEqual(Angle.wrap(-.pi / 2), 1.5 * .pi, accuracy: 1e-12)
        XCTAssertEqual(Angle.wrap(3 * .pi), .pi, accuracy: 1e-9)
        XCTAssertEqual(Angle.wrap(.nan), 0)
        XCTAssertEqual(Angle.wrap(.infinity), 0)
    }

    func testShortestDeltaTakesTheSmallerTurn() {
        XCTAssertEqual(Angle.shortestDelta(from: 0.1, to: Angle.tau - 0.1), -0.2, accuracy: 1e-9)
        XCTAssertEqual(Angle.shortestDelta(from: 0, to: .pi), .pi, accuracy: 1e-12)
        XCTAssertEqual(Angle.separation(0, .pi), .pi, accuracy: 1e-12)
        XCTAssertEqual(Angle.separation(-0.2, 0.2), 0.4, accuracy: 1e-12)
        XCTAssertLessThanOrEqual(Angle.separation(1.2, 5.4), .pi + 1e-9)
    }
}
