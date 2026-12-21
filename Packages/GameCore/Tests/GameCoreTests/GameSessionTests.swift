import XCTest
@testable import GameCore

final class GameSessionTests: XCTestCase {
    func testReadyIgnoresTimeAndIllegalCommands() {
        var session = GameSession(seed: 4, bestScore: 3)
        let before = session

        session.tick(deltaTime: 1)
        session.pause()
        session.resume()
        session.flip()
        session.steer(to: 0.2)
        session.releaseSteer()

        XCTAssertEqual(session.phase, .ready)
        XCTAssertEqual(session.player.direction, 1)
        XCTAssertFalse(session.player.isSteering)
        XCTAssertEqual(session.elapsed, 0)
        XCTAssertEqual(session.score, 0)
        XCTAssertEqual(session.bestScore, 3)
        XCTAssertEqual(session.bodies, before.bodies)
        XCTAssertEqual(session.events, [])
    }

    func testStartPauseResumeAndIgnoredRepeats() {
        var session = GameSession()
        session.start()
        XCTAssertEqual(session.phase, .playing)
        XCTAssertEqual(session.player.angle, .pi / 2, accuracy: 1e-12)
        XCTAssertFalse(session.isNewBest)

        session.start()
        XCTAssertEqual(session.phase, .playing)

        session.pause()
        session.pause()
        XCTAssertEqual(session.phase, .paused)
        session.flip()
        XCTAssertEqual(session.player.direction, 1)

        session.resume()
        XCTAssertEqual(session.phase, .playing)
        session.resume()
        XCTAssertEqual(session.phase, .playing)
    }

    func testDeltaTimeIsClampedAndNonFiniteStepsAreIgnored() {
        var session = startedSession { config in
            config.angularSpeed = 2
            config.maxDelta = 0.05
        }
        let origin = session.player.angle

        session.tick(deltaTime: 5)
        XCTAssertEqual(session.player.angle, origin + 0.1, accuracy: 1e-9)
        XCTAssertEqual(session.elapsed, 0.05, accuracy: 1e-12)

        let held = session.player.angle
        session.tick(deltaTime: .nan)
        session.tick(deltaTime: -.pi)
        session.tick(deltaTime: .infinity)
        session.tick(deltaTime: 0)
        XCTAssertEqual(session.player.angle, held, accuracy: 1e-12)
        XCTAssertEqual(session.elapsed, 0.05, accuracy: 1e-12)

        session.tick(deltaTime: 0.01)
        XCTAssertEqual(session.player.angle, held + 0.02, accuracy: 1e-9)
    }

    func testFlipReversesCoastingAndSteerHoldsTheFingerAngle() {
        var session = startedSession { config in
            config.angularSpeed = 2
            config.maxDelta = 1
        }
        session.flip()
        let flippedFrom = session.player.angle
        session.tick(deltaTime: 0.05)
        XCTAssertEqual(session.player.direction, -1)
        XCTAssertEqual(session.player.angle, Angle.wrap(flippedFrom - 0.1), accuracy: 1e-9)

        session.steer(to: 0.4)
        XCTAssertTrue(session.player.isSteering)
        XCTAssertEqual(session.player.angle, 0.4, accuracy: 1e-12)
        session.tick(deltaTime: 0.2)
        XCTAssertEqual(session.player.angle, 0.4, accuracy: 1e-12)

        session.steer(to: .nan)
        XCTAssertEqual(session.player.angle, 0.4, accuracy: 1e-12)
        XCTAssertTrue(session.player.isSteering)

        session.flip()
        XCTAssertFalse(session.player.isSteering)
        XCTAssertEqual(session.player.direction, 1)

        session.steer(to: -0.3)
        session.releaseSteer()
        XCTAssertFalse(session.player.isSteering)
        XCTAssertEqual(session.player.angle, Angle.wrap(-0.3), accuracy: 1e-12)
    }

    func testPausedAndFinishedRunsDoNotSimulate() {
        var session = startedSession()
        session.placePlayer(angle: 0)
        session.pause()
        session.insert(shard(id: 1, angle: 0, radius: session.config.orbitRadius))
        session.tick(deltaTime: 1)

        XCTAssertEqual(session.phase, .paused)
        XCTAssertEqual(session.score, 0)
        XCTAssertEqual(session.bodies.count, 1)
        XCTAssertEqual(session.elapsed, 0)

        session.resume()
        session.insert(OrbitBody(id: 9, angle: 0, radius: session.config.orbitRadius, kind: .hazard))
        session.tick(deltaTime: 1.0 / 60)
        XCTAssertEqual(session.phase, .gameOver)
        let score = session.score
        session.tick(deltaTime: 1)
        session.flip()
        session.steer(to: 1)
        XCTAssertEqual(session.phase, .gameOver)
        XCTAssertEqual(session.score, score)
        XCTAssertEqual(session.events, [])
        XCTAssertFalse(session.player.isSteering)
    }

    func testCollectingShardsBuildsAComboAndMissingResetsIt() {
        var session = startedSession()
        session.placePlayer(angle: 0)
        session.insert(shard(id: 1, angle: 0, radius: session.config.orbitRadius))
        session.tick(deltaTime: 1.0 / 60)

        XCTAssertEqual(session.events, [.collected(id: 1, points: 10)])
        XCTAssertEqual(session.score, 10)
        XCTAssertEqual(session.combo, 1)
        XCTAssertEqual(session.bestScore, 10)
        XCTAssertTrue(session.isNewBest)
        XCTAssertTrue(session.bodies.isEmpty)
        XCTAssertEqual(session.points(forCombo: 1), 10)
        XCTAssertEqual(session.points(forCombo: 2), 15)
        XCTAssertEqual(session.points(forCombo: 0), 0)

        session.insert(shard(id: 2, angle: 0, radius: session.config.orbitRadius))
        session.tick(deltaTime: 1.0 / 60)
        XCTAssertEqual(session.combo, 2)
        XCTAssertEqual(session.score, 25)
        XCTAssertEqual(session.events, [.collected(id: 2, points: 15)])

        let past = session.config.orbitRadius - session.config.catchBand - 1
        session.insert(shard(id: 3, angle: .pi, radius: past))
        session.tick(deltaTime: 1.0 / 60)
        XCTAssertEqual(session.events, [.missed(id: 3)])
        XCTAssertEqual(session.combo, 0)
        XCTAssertEqual(session.score, 25)
        XCTAssertEqual(session.bestScore, 25)
    }

    func testShardAndHazardInOneStepScoresThenEndsTheRun() {
        var session = startedSession()
        session.placePlayer(angle: 0)
        session.insert(shard(id: 1, angle: 0, radius: session.config.orbitRadius))
        session.insert(OrbitBody(id: 2, angle: 0, radius: session.config.orbitRadius, kind: .hazard))
        session.tick(deltaTime: 1.0 / 60)

        XCTAssertEqual(session.events, [.collected(id: 1, points: 10), .crashed(id: 2)])
        XCTAssertEqual(session.score, 10)
        XCTAssertEqual(session.bestScore, 10)
        XCTAssertTrue(session.isNewBest)
        XCTAssertEqual(session.phase, .gameOver)
        XCTAssertFalse(session.bodies.contains { $0.id == 1 || $0.id == 2 })
    }

    func testHazardEndsTheRunAndNeverLowersTheBestScore() {
        var failed = startedSession(bestScore: 40)
        failed.placePlayer(angle: 1)
        failed.insert(OrbitBody(id: 7, angle: 1, radius: failed.config.orbitRadius, kind: .hazard))
        failed.tick(deltaTime: 1.0 / 60)

        XCTAssertEqual(failed.phase, .gameOver)
        XCTAssertEqual(failed.events, [.crashed(id: 7)])
        XCTAssertEqual(failed.score, 0)
        XCTAssertEqual(failed.bestScore, 40)
        XCTAssertFalse(failed.isNewBest)

        var dodged = startedSession()
        dodged.placePlayer(angle: .pi / 2)
        let past = dodged.config.orbitRadius - dodged.config.catchBand - 5
        dodged.insert(OrbitBody(id: 3, angle: 0, radius: past, kind: .hazard))
        dodged.tick(deltaTime: 1.0 / 60)
        XCTAssertEqual(dodged.phase, .playing)
        XCTAssertEqual(dodged.events, [.dodged(id: 3)])
        XCTAssertTrue(dodged.bodies.isEmpty)
    }

    func testAFastStepStillCatchesABodyThatTunnelsTheRing() {
        var caught = startedSession { config in
            config.orbitRadius = 100
            config.catchBand = 10
            config.catchAngle = 0.5
            config.inboundSpeed = 100
        }
        caught.placePlayer(angle: 0)
        caught.insert(shard(id: 4, angle: 0, radius: 111))
        caught.tick(deltaTime: 1)
        XCTAssertEqual(caught.events, [.collected(id: 4, points: 10)])
        XCTAssertEqual(caught.score, 10)

        var missed = startedSession { config in
            config.orbitRadius = 100
            config.catchBand = 10
            config.catchAngle = 0.2
            config.inboundSpeed = 100
        }
        missed.placePlayer(angle: .pi / 2)
        missed.insert(shard(id: 5, angle: 0, radius: 111))
        missed.tick(deltaTime: 1)
        XCTAssertEqual(missed.events, [.missed(id: 5)])
        XCTAssertEqual(missed.score, 0)
        XCTAssertEqual(missed.combo, 0)
    }

    func testGraceSpawnsShardsThenHazardsAndInsertedIDsStayUnique() {
        var session = startedSession { config in
            config.hazardChance = 1
            config.graceDuration = 1
            config.spawnInterval = 0.5
            config.catchAngle = 0
            config.minimumSpawnGap = 0
            config.inboundSpeed = 0
        }
        session.insert(OrbitBody(id: 5, angle: 0, radius: 20, kind: .shard))
        session.tick(deltaTime: 0.5)
        session.tick(deltaTime: 0.5)
        session.tick(deltaTime: 0.5)

        let spawned = session.bodies.filter { $0.id != 5 }
        XCTAssertEqual(spawned.map(\.kind), [.shard, .shard, .hazard])
        XCTAssertTrue(spawned.allSatisfy { $0.id > 5 })
        XCTAssertEqual(Set(session.bodies.map(\.id)).count, session.bodies.count)
    }

    func testSameSeedReplaysAndRestartKeepsTheBestScore() {
        let first = replay(seed: 99)
        let second = replay(seed: 99)
        XCTAssertEqual(first, second)
        XCTAssertGreaterThan(first.bodies.count, 0)

        let other = replay(seed: 100)
        XCTAssertNotEqual(first.bodies.map(\.angle), other.bodies.map(\.angle))

        var scored = startedSession(seed: 7, bestScore: 2)
        scored.placePlayer(angle: 0)
        scored.insert(shard(id: 1, angle: 0, radius: scored.config.orbitRadius))
        scored.tick(deltaTime: 1.0 / 60)
        let best = scored.bestScore
        XCTAssertGreaterThan(best, 2)

        scored.restart()
        XCTAssertEqual(scored.phase, .playing)
        XCTAssertEqual(scored.score, 0)
        XCTAssertEqual(scored.combo, 0)
        XCTAssertEqual(scored.bestScore, best)
        XCTAssertFalse(scored.isNewBest)
        XCTAssertNotEqual(scored.seed, 7)

        var ready = GameSession(seed: 3, bestScore: 5)
        ready.restart()
        XCTAssertEqual(ready.phase, .playing)
        XCTAssertEqual(ready.bestScore, 5)
        XCTAssertEqual(ready.score, 0)

        let restarted = replayAndRestart(seed: 11)
        XCTAssertEqual(restarted, replayAndRestart(seed: 11))
    }

    func testSpeedRisesWithElapsedTime() {
        var session = startedSession { config in
            config.inboundSpeed = 100
            config.difficultyPeriod = 10
            config.difficultyStep = 1
            config.maxSpeedMultiplier = 3
            config.catchAngle = 0
        }
        session.insert(OrbitBody(id: 1, angle: 0, radius: 1_000, kind: .shard))
        XCTAssertEqual(session.speedMultiplier(at: 0), 1, accuracy: 1e-12)

        session.tick(deltaTime: 1)
        XCTAssertEqual(session.bodies[0].radius, 900, accuracy: 1e-9)
        XCTAssertEqual(session.elapsed, 1, accuracy: 1e-12)
        XCTAssertEqual(session.speedMultiplier(at: session.elapsed), 1.1, accuracy: 1e-12)

        session.tick(deltaTime: 1)
        XCTAssertEqual(session.bodies[0].radius, 790, accuracy: 1e-9)
    }

    func testALongRunKeepsScoreAndAnglesInRange() {
        var session = GameSession(config: .standard, seed: 12_345)
        session.start()
        var previousBest = session.bestScore

        for _ in 0..<480 {
            session.tick(deltaTime: 1.0 / 60.0)
            XCTAssertGreaterThanOrEqual(session.score, 0)
            XCTAssertGreaterThanOrEqual(session.combo, 0)
            XCTAssertGreaterThanOrEqual(session.bestScore, session.score)
            XCTAssertGreaterThanOrEqual(session.bestScore, previousBest)
            previousBest = session.bestScore
            for body in session.bodies {
                XCTAssertTrue(body.radius.isFinite)
                XCTAssertGreaterThanOrEqual(body.angle, 0)
                XCTAssertLessThan(body.angle, Angle.tau + 1e-9)
            }
        }

        XCTAssertTrue(session.phase == .playing || session.phase == .gameOver)
    }

    func testHUDSnapshotMirrorsTheSession() {
        let session = startedSession(bestScore: 4)
        let snapshot = HUDSnapshot(session: session)
        XCTAssertEqual(snapshot.phase, session.phase)
        XCTAssertEqual(snapshot.score, session.score)
        XCTAssertEqual(snapshot.bestScore, 4)
        XCTAssertEqual(snapshot.combo, 0)
        XCTAssertFalse(snapshot.isNewBest)
    }

    private func startedSession(
        seed: UInt64 = 1,
        bestScore: Int = 0,
        configure: (inout GameConfig) -> Void = { _ in }
    ) -> GameSession {
        var config = GameConfig(
            angularSpeed: 0,
            spawnInterval: 10_000,
            inboundSpeed: 0,
            maxDelta: 1,
            difficultyStep: 0
        )
        configure(&config)
        var session = GameSession(config: config, seed: seed, bestScore: bestScore)
        session.start()
        return session
    }

    private func shard(id: Int, angle: Double, radius: Double) -> OrbitBody {
        OrbitBody(id: id, angle: angle, radius: radius, kind: .shard)
    }

    private func replay(seed: UInt64) -> GameSession {
        var config = GameConfig.standard
        config.hazardChance = 0
        config.minimumSpawnGap = 0
        var session = GameSession(config: config, seed: seed)
        session.start()
        for _ in 0..<180 {
            session.tick(deltaTime: 1.0 / 60.0)
        }
        return session
    }

    private func replayAndRestart(seed: UInt64) -> GameSession {
        var session = replay(seed: seed)
        session.restart()
        for _ in 0..<30 {
            session.tick(deltaTime: 1.0 / 60.0)
        }
        return session
    }
}
