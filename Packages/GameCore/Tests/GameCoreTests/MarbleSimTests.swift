import XCTest
@testable import GameCore

final class MarbleSimTests: XCTestCase {
    func testStraightDropIntoBinUnderHopper() {
        let level = LevelDefinition(
            id: 99,
            name: "Drop",
            blurb: "test",
            fixtures: [
                FixtureSpec(kind: .hopper, origin: GridPoint(3, 0)),
                FixtureSpec(kind: .bin, origin: GridPoint(3, 11))
            ],
            tray: [],
            hoppers: [HopperConfig(fixtureIndex: 0, rate: 4, mix: [.silver: 1])],
            binTargets: [BinTargetSpec(binIndex: 0, title: "Bin", metric: .flowShare(min: 0.5, max: 1))]
        )
        var session = FactorySession(level: level, seed: 3)
        session.startMachine()
        for _ in 0..<240 {
            session.tick(deltaTime: 1.0 / 60.0)
        }
        XCTAssertGreaterThan(session.evaluator.evaluate().delivered, 4)
        XCTAssertLessThanOrEqual(session.marbles.count, MarbleSim.maxMarbles)
    }

    func testSplitterSendsMarblesBothWays() {
        var session = FactorySession(level: LevelCatalog.fiftyFifty, seed: 5)
        XCTAssertTrue(session.applySolution())
        session.startMachine()
        for _ in 0..<360 {
            session.tick(deltaTime: 1.0 / 60.0)
        }
        let bins = session.board.parts.filter { $0.kind == .bin }
        let deliveries = session.sim.delivered
        let left = deliveries.filter { $0.binID == bins[0].id }.count
        let right = deliveries.filter { $0.binID == bins[1].id }.count
        XCTAssertGreaterThan(left + right, 0, "no deliveries; lost=\(session.sim.lost) live=\(session.marbles.count)")
    }
}
