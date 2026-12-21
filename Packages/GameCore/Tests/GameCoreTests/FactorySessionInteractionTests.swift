import XCTest
@testable import GameCore

final class FactorySessionInteractionTests: XCTestCase {
    func testTapSelectsThenRotatesAChute() {
        var session = FactorySession(level: LevelCatalog.firstPour, seed: 1)
        XCTAssertTrue(session.place(.chute, origin: GridPoint(2, 1), facing: .east))
        let chute = session.board.part(at: GridPoint(2, 1))
        XCTAssertEqual(chute?.facing, .east)

        session.selectPart(id: nil)
        XCTAssertTrue(session.tapPart(at: GridPoint(2, 1)))
        XCTAssertEqual(session.selectedPartID, chute?.id)
        XCTAssertEqual(session.board.part(at: GridPoint(2, 1))?.facing, .east)

        XCTAssertTrue(session.rotateSelected())
        XCTAssertEqual(session.board.part(at: GridPoint(2, 1))?.facing, .south)
        XCTAssertTrue(session.rotateSelected())
        XCTAssertEqual(session.board.part(at: GridPoint(2, 1))?.facing, .west)
    }

    func testMoveRelocatesAPlacedPart() {
        var session = FactorySession(level: LevelCatalog.firstPour, seed: 1)
        XCTAssertTrue(session.place(.pipeStraight, origin: GridPoint(2, 1), facing: .south))
        let id = session.board.part(at: GridPoint(2, 1))!.id
        XCTAssertTrue(session.movePart(id: id, to: GridPoint(3, 2)))
        XCTAssertNil(session.board.part(at: GridPoint(2, 1)))
        XCTAssertEqual(session.board.part(at: GridPoint(3, 2))?.id, id)
        XCTAssertFalse(session.movePart(id: id, to: GridPoint(2, 0)))
    }

    func testTwoTapChainLinksMotorToCogAndCogToConveyor() {
        var session = FactorySession(level: LevelCatalog.chainDrive, seed: 2)
        XCTAssertTrue(session.place(.smallCog, origin: GridPoint(0, 7)))
        XCTAssertTrue(session.place(.smallCog, origin: GridPoint(1, 7)))
        XCTAssertTrue(session.place(.smallCog, origin: GridPoint(5, 7)))
        XCTAssertTrue(session.place(.conveyor2, origin: GridPoint(5, 5)))

        session.beginChain()
        XCTAssertTrue(session.tapCogForChain(at: GridPoint(1, 7)))
        XCTAssertNotNil(session.pendingChainCog)
        XCTAssertTrue(session.tapCogForChain(at: GridPoint(5, 7)))
        XCTAssertNil(session.pendingChainCog)
        XCTAssertEqual(session.board.chains.count, 1)

        session.beginChain()
        XCTAssertTrue(session.tapCogForChain(at: GridPoint(5, 7)))
        XCTAssertTrue(session.tapCogForChain(at: GridPoint(5, 5)))
        XCTAssertEqual(session.board.chains.count, 2)

        let belt = session.board.part(at: GridPoint(5, 5))!
        XCTAssertEqual(session.power.conveyor(for: belt.id)?.powered, true)
        let cog = session.board.part(at: GridPoint(5, 7))!
        XCTAssertGreaterThan(session.power.spin(for: cog.id)?.rpm ?? 0, 0)
    }

    func testEveryTrayPartHasAUsageHint() {
        for kind in PartKind.allCases {
            XCTAssertFalse(kind.usageHint.isEmpty, kind.rawValue)
            XCTAssertFalse(kind.displayName.isEmpty, kind.rawValue)
        }
        XCTAssertTrue(PartKind.chain.usageHint.localizedCaseInsensitiveContains("tap two"))
        XCTAssertTrue(PartKind.chute.usageHint.localizedCaseInsensitiveContains("rotate"))
    }
}
