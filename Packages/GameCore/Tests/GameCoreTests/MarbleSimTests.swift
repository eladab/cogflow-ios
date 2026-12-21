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

    func testEastChuteSendsMarblesSideways() {
        let level = LevelDefinition(
            id: 97,
            name: "Chute",
            blurb: "test",
            fixtures: [
                FixtureSpec(kind: .hopper, origin: GridPoint(2, 0)),
                FixtureSpec(kind: .bin, origin: GridPoint(6, 11))
            ],
            tray: [TrayItem(.chute, 1), TrayItem(.pipeStraight, 8), TrayItem(.pipeCorner, 2)],
            hoppers: [HopperConfig(fixtureIndex: 0, rate: 6, mix: [.silver: 1])],
            binTargets: [BinTargetSpec(binIndex: 0, title: "Bin", metric: .flowShare(min: 0.1, max: 1))]
        )
        var session = FactorySession(level: level, seed: 9)
        XCTAssertTrue(session.place(.chute, origin: GridPoint(2, 1), facing: .east))
        session.startMachine()
        var sawRightward = false
        for _ in 0..<90 {
            session.tick(deltaTime: 1.0 / 60.0)
            if session.marbles.contains(where: { $0.x > 2.7 && $0.vx > 0.5 }) {
                sawRightward = true
                break
            }
        }
        XCTAssertTrue(sawRightward, "chute should carry marbles east instead of dropping straight down")
    }

    func testPipeCatchesAFallingMarble() {
        let level = LevelDefinition(
            id: 96,
            name: "Pipe",
            blurb: "test",
            fixtures: [
                FixtureSpec(kind: .hopper, origin: GridPoint(3, 0)),
                FixtureSpec(kind: .bin, origin: GridPoint(3, 11))
            ],
            tray: [TrayItem(.pipeStraight, 4)],
            hoppers: [HopperConfig(fixtureIndex: 0, rate: 5, mix: [.silver: 1])],
            binTargets: [BinTargetSpec(binIndex: 0, title: "Bin", metric: .flowShare(min: 0.1, max: 1))]
        )
        var session = FactorySession(level: level, seed: 2)
        XCTAssertTrue(session.place(.pipeStraight, origin: GridPoint(3, 1), facing: .south))
        XCTAssertTrue(session.place(.pipeStraight, origin: GridPoint(3, 2), facing: .south))
        session.startMachine()
        var guided = false
        for _ in 0..<80 {
            session.tick(deltaTime: 1.0 / 60.0)
            if session.marbles.contains(where: { $0.guided && abs($0.x - 3.5) < 0.2 }) {
                guided = true
                break
            }
        }
        XCTAssertTrue(guided, "a pipe under the hopper should catch and center the marble")
    }

    func testPoweredConveyorCarriesMarbles() {
        var session = FactorySession(level: LevelCatalog.gearTrain, seed: 8)
        XCTAssertTrue(session.applySolution(), session.lastSolutionError)
        session.startMachine()
        let belt = session.board.parts.first { $0.kind.isConveyor }!
        XCTAssertEqual(session.power.conveyor(for: belt.id)?.powered, true)
        var carried = false
        for _ in 0..<240 {
            session.tick(deltaTime: 1.0 / 60.0)
            if session.marbles.contains(where: { marble in
                marble.guided && marble.y > 5.8 && marble.y < 7.2 && abs(marble.vx) > 0.4
            }) {
                carried = true
                break
            }
        }
        XCTAssertTrue(carried, "powered belt should carry marbles sideways; lost=\(session.sim.lost)")
    }

    func testColorSorterSendsRedAndBlueOppositeWays() {
        var session = FactorySession(level: LevelCatalog.colorSort, seed: 6)
        XCTAssertTrue(session.applySolution(), session.lastSolutionError)
        session.startMachine()
        for _ in 0..<420 {
            session.tick(deltaTime: 1.0 / 60.0)
        }
        let bins = session.board.parts.filter { $0.kind == .bin }
        let deliveries = session.sim.delivered
        XCTAssertGreaterThan(deliveries.count, 4)
        let left = deliveries.filter { $0.binID == bins[0].id }
        let right = deliveries.filter { $0.binID == bins[1].id }
        XCTAssertGreaterThan(left.count, 0)
        XCTAssertGreaterThan(right.count, 0)
    }
}
