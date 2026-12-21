import XCTest
@testable import GameCore

final class LevelCatalogTests: XCTestCase {
    func testEightHandcraftedLevelsAreStructurallyValid() {
        XCTAssertEqual(LevelCatalog.all.count, 8)
        XCTAssertEqual(LevelCatalog.all.map(\.id), Array(1...8))
        XCTAssertEqual(Set(LevelCatalog.all.map(\.name)).count, 8)

        for level in LevelCatalog.all {
            XCTAssertFalse(level.blurb.isEmpty, level.name)
            XCTAssertFalse(level.tutorialHint.isEmpty, level.name)
            XCTAssertFalse(level.hintOrigins.isEmpty, level.name)
            XCTAssertFalse(level.fixtures.isEmpty, level.name)
            XCTAssertFalse(level.hoppers.isEmpty, level.name)
            XCTAssertFalse(level.binTargets.isEmpty, level.name)
            XCTAssertGreaterThan(level.holdDuration, 0)

            var occupied: Set<GridPoint> = []
            var hopperCount = 0
            var binCount = 0
            for fixture in level.fixtures {
                XCTAssertTrue(fixture.kind.isFixture, "\(level.name) fixture \(fixture.kind)")
                let part = PlacedPart(id: 0, kind: fixture.kind, origin: fixture.origin, facing: fixture.facing, isFixture: true)
                for cell in part.occupiedCells {
                    XCTAssertTrue(Grid.contains(cell), "\(level.name) \(fixture.kind) out of bounds at \(cell)")
                    XCTAssertFalse(occupied.contains(cell), "\(level.name) overlap at \(cell)")
                    occupied.insert(cell)
                }
                if fixture.kind == .hopper { hopperCount += 1 }
                if fixture.kind == .bin { binCount += 1 }
            }
            XCTAssertGreaterThan(hopperCount, 0, level.name)
            XCTAssertGreaterThan(binCount, 0, level.name)

            for hopper in level.hoppers {
                XCTAssertGreaterThanOrEqual(hopper.fixtureIndex, 0)
                XCTAssertLessThan(hopper.fixtureIndex, hopperCount)
                XCTAssertGreaterThan(hopper.rate, 0)
                XCTAssertFalse(hopper.mix.isEmpty)
            }
            for target in level.binTargets {
                XCTAssertGreaterThanOrEqual(target.binIndex, 0)
                XCTAssertLessThan(target.binIndex, binCount)
            }
            for item in level.tray {
                XCTAssertFalse(item.kind.isFixture, "\(level.name) tray has fixture \(item.kind)")
                XCTAssertGreaterThan(item.count, 0)
            }

            let board = level.makeBoard()
            XCTAssertEqual(board.parts.filter { $0.kind == .hopper }.count, hopperCount)
            XCTAssertEqual(board.parts.filter { $0.kind == .bin }.count, binCount)
            let win = level.resolvedWinConfig(board: board)
            XCTAssertEqual(win.targets.count, level.binTargets.count)
        }
    }

    func testNamedLevelsMatchTheCampaignBeats() {
        XCTAssertEqual(LevelCatalog.level(id: 1)?.name, "First Pour")
        XCTAssertEqual(LevelCatalog.level(id: 2)?.name, "Gear Train")
        XCTAssertEqual(LevelCatalog.level(id: 3)?.name, "Chain Drive")
        XCTAssertEqual(LevelCatalog.level(id: 4)?.name, "Fifty-Fifty")
        XCTAssertEqual(LevelCatalog.level(id: 5)?.name, "Uneven Split")
        XCTAssertEqual(LevelCatalog.level(id: 6)?.name, "Color Sort")
        XCTAssertEqual(LevelCatalog.level(id: 7)?.name, "Reverse Flow")
        XCTAssertEqual(LevelCatalog.level(id: 8)?.name, "Grand Foundry")
    }

    func testEachLevelSolutionPlacesWithoutConflict() {
        for level in LevelCatalog.all {
            var session = FactorySession(level: level, seed: 7)
            XCTAssertTrue(session.applySolution(), "solution failed to place for \(level.name): \(session.lastSolutionError)")
            XCTAssertFalse(session.power.hasJam, "solution jams on \(level.name)")
        }
    }

    func testEachLevelSolutionCanReachAWin() {
        for level in LevelCatalog.all {
            var session = FactorySession(level: level, seed: 11)
            XCTAssertTrue(session.applySolution(), "\(level.name): \(session.lastSolutionError)")
            session.startMachine()
            for _ in 0..<1_800 {
                session.tick(deltaTime: 1.0 / 60.0)
                if session.evaluator.won { break }
            }
            let snap = session.evaluator.evaluate()
            XCTAssertTrue(
                session.evaluator.won,
                "\(level.name) did not win: delivered=\(snap.delivered) lost=\(snap.lost) live=\(session.marbles.count) gauges=\(snap.gauges.map { "\($0.title)=\(String(format: "%.2f", $0.value))" }) throughput=\(String(format: "%.2f", snap.throughput)) jam=\(session.power.hasJam)"
            )
        }
    }
}
