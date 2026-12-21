import XCTest
@testable import GameCore

final class BoardLayoutTests: XCTestCase {
    func testViewPointYDownMapsToTheSameCellAsSceneYUp() {
        let layout = BoardLayout.fit(viewWidth: 390, viewHeight: 844)
        let topCenter = layout.center(of: GridPoint(3, 0))
        let viewY = layout.viewHeight - topCenter.y
        XCTAssertEqual(layout.cell(atViewX: topCenter.x, y: viewY), GridPoint(3, 0))
        XCTAssertEqual(layout.cell(atSceneX: topCenter.x, y: topCenter.y), GridPoint(3, 0))
    }

    func testDraggingDownTheScreenMovesTowardHigherGridRows() {
        let layout = BoardLayout.fit(viewWidth: 390, viewHeight: 844)
        let top = layout.center(of: GridPoint(2, 1))
        let bottom = layout.center(of: GridPoint(2, 10))
        let topViewY = layout.viewHeight - top.y
        let bottomViewY = layout.viewHeight - bottom.y
        XCTAssertLessThan(topViewY, bottomViewY, "SwiftUI Y grows downward")
        XCTAssertEqual(layout.cell(atViewX: top.x, y: topViewY)?.y, 1)
        XCTAssertEqual(layout.cell(atViewX: bottom.x, y: bottomViewY)?.y, 10)
    }

    func testUnconvertedViewYWouldPickTheOppositeRow() {
        let layout = BoardLayout.fit(viewWidth: 390, viewHeight: 844)
        let top = layout.center(of: GridPoint(4, 0))
        let viewY = layout.viewHeight - top.y
        let wrong = layout.cell(atSceneX: top.x, y: viewY)
        XCTAssertNotEqual(wrong, GridPoint(4, 0))
        XCTAssertEqual(layout.cell(atViewX: top.x, y: viewY), GridPoint(4, 0))
    }
}
