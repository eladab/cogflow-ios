import XCTest
@testable import GameCore

final class BoardPlacementTests: XCTestCase {
    func testGridBoundsAreEightByTwelve() {
        XCTAssertEqual(Grid.columns, 8)
        XCTAssertEqual(Grid.rows, 12)
        XCTAssertTrue(Grid.contains(GridPoint(0, 0)))
        XCTAssertTrue(Grid.contains(GridPoint(7, 11)))
        XCTAssertFalse(Grid.contains(GridPoint(-1, 0)))
        XCTAssertFalse(Grid.contains(GridPoint(8, 0)))
        XCTAssertFalse(Grid.contains(GridPoint(0, 12)))
    }

    func testPlaceRejectsOutOfBoundsAndOverlap() {
        var board = Board(
            fixtures: [FixtureSpec(kind: .wall, origin: GridPoint(2, 2))],
            tray: [TrayItem(.smallCog, 2), TrayItem(.largeCog, 1), TrayItem(.conveyor3, 1)]
        )
        XCTAssertFalse(board.canPlace(.smallCog, origin: GridPoint(2, 2)))
        XCTAssertFalse(board.canPlace(.smallCog, origin: GridPoint(8, 0)))
        XCTAssertFalse(board.canPlace(.largeCog, origin: GridPoint(7, 0)))
        XCTAssertFalse(board.canPlace(.conveyor3, origin: GridPoint(6, 3)))
        XCTAssertTrue(board.canPlace(.conveyor3, origin: GridPoint(5, 3)))

        XCTAssertNotNil(try? board.place(.smallCog, origin: GridPoint(0, 0)).get())
        XCTAssertEqual(board.remaining(.smallCog), 1)
        XCTAssertFalse(board.canPlace(.smallCog, origin: GridPoint(0, 0)))
    }

    func testRotateCyclesFacingAndSplitterRatio() {
        var board = Board(tray: [TrayItem(.chute, 1), TrayItem(.splitter, 1), TrayItem(.pipeStraight, 1)])
        let chute = try! board.place(.chute, origin: GridPoint(1, 1), facing: .south).get()
        XCTAssertTrue(board.rotate(id: chute.id))
        XCTAssertEqual(board.part(id: chute.id)?.facing, .west)

        let splitter = try! board.place(.splitter, origin: GridPoint(3, 3), split: .even).get()
        XCTAssertTrue(board.rotate(id: splitter.id))
        XCTAssertEqual(board.part(id: splitter.id)?.split, .seventyThirty)
        XCTAssertTrue(board.rotate(id: splitter.id))
        XCTAssertEqual(board.part(id: splitter.id)?.split, .thirtySeventy)

        let pipe = try! board.place(.pipeStraight, origin: GridPoint(5, 5), facing: .south).get()
        XCTAssertTrue(board.rotate(id: pipe.id))
        XCTAssertEqual(board.part(id: pipe.id)?.facing, .east)
        XCTAssertTrue(board.rotate(id: pipe.id))
        XCTAssertEqual(board.part(id: pipe.id)?.facing, .south)
    }

    func testRemoveReturnsPartToTrayAndClearsChains() {
        var board = Board(
            fixtures: [FixtureSpec(kind: .motor, origin: GridPoint(0, 0))],
            tray: [TrayItem(.smallCog, 2), TrayItem(.chain, 1)]
        )
        let a = try! board.place(.smallCog, origin: GridPoint(1, 0)).get()
        let b = try! board.place(.smallCog, origin: GridPoint(4, 0)).get()
        XCTAssertNotNil(try? board.addChain(a.id, b.id).get())
        XCTAssertEqual(board.chains.count, 1)
        XCTAssertTrue(board.remove(id: a.id))
        XCTAssertEqual(board.remaining(.smallCog), 1)
        XCTAssertEqual(board.remaining(.chain), 1)
        XCTAssertTrue(board.chains.isEmpty)
        XCTAssertFalse(board.remove(id: board.parts[0].id))
    }

    func testFixturesCannotBePlacedFromTray() {
        var board = Board(tray: [TrayItem(.wall, 1), TrayItem(.motor, 1)])
        XCTAssertFalse(board.canPlace(.wall, origin: GridPoint(1, 1)))
        if case .failure(let error) = board.place(.motor, origin: GridPoint(1, 1)) {
            XCTAssertEqual(error, .fixtureLocked)
        } else {
            XCTFail("motor should stay a fixture")
        }
    }

    func testPreviewReportsValidity() {
        let board = Board(
            fixtures: [FixtureSpec(kind: .bin, origin: GridPoint(0, 0))],
            tray: [TrayItem(.pipeStraight, 1)]
        )
        let good = board.placementPreview(.pipeStraight, origin: GridPoint(2, 2))
        XCTAssertTrue(good.isValid)
        let bad = board.placementPreview(.pipeStraight, origin: GridPoint(0, 0))
        XCTAssertFalse(bad.isValid)
        XCTAssertTrue(bad.inBounds)
    }

    func testMoveKeepsTrayCountAndRejectsOverlap() {
        var board = Board(
            fixtures: [FixtureSpec(kind: .wall, origin: GridPoint(4, 4))],
            tray: [TrayItem(.smallCog, 1), TrayItem(.conveyor2, 1)]
        )
        let cog = try! board.place(.smallCog, origin: GridPoint(1, 1)).get()
        XCTAssertEqual(board.remaining(.smallCog), 0)
        XCTAssertTrue(board.move(id: cog.id, to: GridPoint(2, 2)))
        XCTAssertEqual(board.part(id: cog.id)?.origin, GridPoint(2, 2))
        XCTAssertEqual(board.remaining(.smallCog), 0)
        XCTAssertFalse(board.move(id: cog.id, to: GridPoint(4, 4)))
        XCTAssertEqual(board.part(id: cog.id)?.origin, GridPoint(2, 2))
    }

    func testChainCanLinkACogToAConveyor() {
        var board = Board(
            fixtures: [FixtureSpec(kind: .motor, origin: GridPoint(0, 2))],
            tray: [TrayItem(.smallCog, 1), TrayItem(.conveyor2, 1), TrayItem(.chain, 1)]
        )
        let cog = try! board.place(.smallCog, origin: GridPoint(1, 2)).get()
        let belt = try! board.place(.conveyor2, origin: GridPoint(4, 2)).get()
        XCTAssertTrue(board.canChain(cog.id, belt.id))
        XCTAssertNotNil(try? board.addChain(cog.id, belt.id).get())
    }
}
