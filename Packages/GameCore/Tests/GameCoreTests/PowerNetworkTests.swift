import XCTest
@testable import GameCore

final class PowerNetworkTests: XCTestCase {
    func testMotorSpinsClockwiseAtConstantRPM() {
        let board = Board(fixtures: [FixtureSpec(kind: .motor, origin: GridPoint(1, 1))])
        let motor = board.parts[0]
        let state = PowerNetwork.solve(board)
        let spin = state.spin(for: motor.id)
        XCTAssertEqual(spin?.direction, 1)
        XCTAssertEqual(spin?.rpm ?? 0, 60, accuracy: 0.001)
        XCTAssertFalse(state.hasJam)
    }

    func testMeshingReversesSpin() {
        var board = Board(
            fixtures: [FixtureSpec(kind: .motor, origin: GridPoint(2, 2))],
            tray: [TrayItem(.smallCog, 1)]
        )
        let motor = board.parts[0]
        let cog = try! board.place(.smallCog, origin: GridPoint(3, 2)).get()
        let state = PowerNetwork.solve(board)
        XCTAssertEqual(state.spin(for: motor.id)?.direction, 1)
        XCTAssertEqual(state.spin(for: cog.id)?.direction, -1)
        XCTAssertEqual(state.spin(for: cog.id)?.rpm ?? 0, 60, accuracy: 0.001)
        XCTAssertFalse(state.hasJam)
    }

    func testTwoMeshesRestoreDirection() {
        var board = Board(
            fixtures: [FixtureSpec(kind: .motor, origin: GridPoint(1, 1))],
            tray: [TrayItem(.smallCog, 2)]
        )
        let a = try! board.place(.smallCog, origin: GridPoint(2, 1)).get()
        let b = try! board.place(.smallCog, origin: GridPoint(3, 1)).get()
        let state = PowerNetwork.solve(board)
        XCTAssertEqual(state.spin(for: a.id)?.direction, -1)
        XCTAssertEqual(state.spin(for: b.id)?.direction, 1)
    }

    func testLargeCogHalvesRPMAndDoublesTeeth() {
        var board = Board(
            fixtures: [FixtureSpec(kind: .motor, origin: GridPoint(0, 1))],
            tray: [TrayItem(.largeCog, 1)]
        )
        let large = try! board.place(.largeCog, origin: GridPoint(1, 0)).get()
        let state = PowerNetwork.solve(board)
        XCTAssertEqual(state.spin(for: large.id)?.direction, -1)
        XCTAssertEqual(state.spin(for: large.id)?.rpm ?? 0, 30, accuracy: 0.001)
    }

    func testSmallCogDrivenByLargeSpeedsUp() {
        var board = Board(
            fixtures: [FixtureSpec(kind: .motor, origin: GridPoint(0, 0))],
            tray: [TrayItem(.largeCog, 1), TrayItem(.smallCog, 1)]
        )
        let large = try! board.place(.largeCog, origin: GridPoint(1, 0)).get()
        let small = try! board.place(.smallCog, origin: GridPoint(3, 0)).get()
        let state = PowerNetwork.solve(board)
        XCTAssertEqual(state.spin(for: large.id)?.rpm ?? 0, 30, accuracy: 0.001)
        XCTAssertEqual(state.spin(for: small.id)?.direction, 1)
        XCTAssertEqual(state.spin(for: small.id)?.rpm ?? 0, 60, accuracy: 0.001)
    }

    func testChainKeepsDirectionAndScalesSpeed() {
        var board = Board(
            fixtures: [FixtureSpec(kind: .motor, origin: GridPoint(0, 2))],
            tray: [TrayItem(.smallCog, 1), TrayItem(.largeCog, 1), TrayItem(.chain, 1)]
        )
        let small = try! board.place(.smallCog, origin: GridPoint(1, 2)).get()
        let large = try! board.place(.largeCog, origin: GridPoint(4, 1)).get()
        XCTAssertTrue(board.canChain(small.id, large.id))
        _ = board.addChain(small.id, large.id)
        let state = PowerNetwork.solve(board)
        XCTAssertEqual(state.spin(for: small.id)?.direction, -1)
        XCTAssertEqual(state.spin(for: large.id)?.direction, -1)
        XCTAssertEqual(state.spin(for: large.id)?.rpm ?? 0, 30, accuracy: 0.001)
        XCTAssertFalse(state.hasJam)
    }

    func testEvenGearLoopDoesNotJam() {
        var loop = Board(
            fixtures: [FixtureSpec(kind: .motor, origin: GridPoint(1, 1))],
            tray: [TrayItem(.smallCog, 3)]
        )
        _ = loop.place(.smallCog, origin: GridPoint(2, 1))
        _ = loop.place(.smallCog, origin: GridPoint(2, 2))
        _ = loop.place(.smallCog, origin: GridPoint(1, 2))
        let state = PowerNetwork.solve(loop)
        XCTAssertFalse(state.hasJam)
    }

    func testMeshAndChainConflictJams() {
        var board = Board(
            fixtures: [FixtureSpec(kind: .motor, origin: GridPoint(0, 0))],
            tray: [TrayItem(.largeCog, 1), TrayItem(.chain, 1)]
        )
        let motor = board.parts[0]
        let large = try! board.place(.largeCog, origin: GridPoint(1, 0)).get()
        XCTAssertTrue(board.meshes(motor, large))
        XCTAssertTrue(board.canChain(motor.id, large.id))
        _ = board.addChain(motor.id, large.id)
        let jammed = PowerNetwork.solve(board)
        XCTAssertTrue(jammed.hasJam)
        XCTAssertTrue(jammed.spins.values.contains { $0.jammed })
    }

    func testMeshPlusChainOnSamePairJams() {
        var board = Board(
            fixtures: [FixtureSpec(kind: .motor, origin: GridPoint(1, 1))],
            tray: [TrayItem(.smallCog, 1), TrayItem(.chain, 1)]
        )
        let motor = board.parts[0]
        let cog = try! board.place(.smallCog, origin: GridPoint(2, 1)).get()
        XCTAssertTrue(board.meshes(motor, cog))
        // Distance between adjacent small cogs is 1.0, below the chain minimum, so chain is rejected.
        XCTAssertFalse(board.canChain(motor.id, cog.id))
    }

    func testConveyorTakesBeltDirectionFromCogBelow() {
        var board = Board(
            fixtures: [FixtureSpec(kind: .motor, origin: GridPoint(1, 4))],
            tray: [TrayItem(.smallCog, 2), TrayItem(.conveyor2, 1)]
        )
        _ = board.place(.smallCog, origin: GridPoint(1, 3))
        let driver = try! board.place(.smallCog, origin: GridPoint(1, 2)).get()
        let belt = try! board.place(.conveyor2, origin: GridPoint(1, 1)).get()
        let state = PowerNetwork.solve(board)
        XCTAssertEqual(state.spin(for: driver.id)?.direction, 1)
        XCTAssertEqual(state.conveyor(for: belt.id)?.powered, true)
        XCTAssertEqual(state.conveyor(for: belt.id)?.direction, 1)
    }

    func testUnpoweredConveyorStaysIdle() {
        var board = Board(tray: [TrayItem(.conveyor2, 1), TrayItem(.smallCog, 1)])
        let belt = try! board.place(.conveyor2, origin: GridPoint(2, 2)).get()
        _ = board.place(.smallCog, origin: GridPoint(2, 3))
        let state = PowerNetwork.solve(board)
        XCTAssertEqual(state.conveyor(for: belt.id)?.powered, false)
    }

    func testAdjacentCogMeshesAndSpinsFromMotor() {
        var board = Board(
            fixtures: [FixtureSpec(kind: .motor, origin: GridPoint(1, 9))],
            tray: [TrayItem(.smallCog, 1)]
        )
        let motor = board.parts[0]
        let cog = try! board.place(.smallCog, origin: GridPoint(1, 8)).get()
        XCTAssertTrue(board.meshes(motor, cog))
        let state = PowerNetwork.solve(board)
        XCTAssertEqual(state.spin(for: cog.id)?.rpm ?? 0, 60, accuracy: 0.001)
        XCTAssertEqual(state.spin(for: cog.id)?.direction, -1)
        XCTAssertFalse(state.hasJam)
    }

    func testConveyorTakesPowerFromCogOnTheLeft() {
        var board = Board(
            fixtures: [FixtureSpec(kind: .motor, origin: GridPoint(0, 3))],
            tray: [TrayItem(.smallCog, 1), TrayItem(.conveyor2, 1)]
        )
        _ = board.place(.smallCog, origin: GridPoint(1, 3))
        let belt = try! board.place(.conveyor2, origin: GridPoint(2, 3)).get()
        let state = PowerNetwork.solve(board)
        XCTAssertEqual(state.conveyor(for: belt.id)?.powered, true)
        XCTAssertNotEqual(state.conveyor(for: belt.id)?.direction, 0)
    }

    func testChainTransfersPowerFromCogToConveyor() {
        var board = Board(
            fixtures: [FixtureSpec(kind: .motor, origin: GridPoint(0, 4))],
            tray: [TrayItem(.smallCog, 1), TrayItem(.conveyor3, 1), TrayItem(.chain, 1)]
        )
        let cog = try! board.place(.smallCog, origin: GridPoint(1, 4)).get()
        let belt = try! board.place(.conveyor3, origin: GridPoint(4, 2)).get()
        XCTAssertTrue(board.canChain(cog.id, belt.id))
        _ = board.addChain(cog.id, belt.id)
        let state = PowerNetwork.solve(board)
        XCTAssertGreaterThan(state.spin(for: cog.id)?.rpm ?? 0, 0)
        XCTAssertEqual(state.conveyor(for: belt.id)?.powered, true)
        XCTAssertEqual(state.conveyor(for: belt.id)?.direction, state.spin(for: cog.id)?.direction)
        XCTAssertFalse(state.hasJam)
    }

    func testChainDriveSolutionPowersTheFarBelt() {
        var session = FactorySession(level: LevelCatalog.chainDrive, seed: 4)
        XCTAssertTrue(session.applySolution(), session.lastSolutionError)
        let belt = session.board.parts.first { $0.kind.isConveyor }
        XCTAssertNotNil(belt)
        XCTAssertEqual(session.power.conveyor(for: belt!.id)?.powered, true)
        XCTAssertFalse(session.power.hasJam)
        let spinning = session.power.spins.values.filter { $0.rpm > 0 }
        XCTAssertGreaterThanOrEqual(spinning.count, 3)
    }
}
