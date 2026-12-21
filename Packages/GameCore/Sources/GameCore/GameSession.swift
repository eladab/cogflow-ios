import Foundation

/// Deterministic orbit game.
///
/// The craft coasts around a ring. Call `steer(to:)` while a finger is down,
/// `flip()` on a tap, and `tick(deltaTime:)` once per frame. Shards that cross
/// the craft's arc score. Hazards that cross it end the run. Time only advances
/// while the phase is `playing`, and each step is clamped to `GameConfig.maxDelta`.
///
/// `insert(_:)` and `placePlayer(angle:)` exist so a scene, a scripted intro, or a
/// test can drop bodies into the world. `start()` and `restart()` clear them.
public struct GameSession: Equatable, Sendable {
    public let config: GameConfig
    public let seed: UInt64
    public private(set) var phase: PlayPhase
    public private(set) var player: PlayerCraft
    public private(set) var bodies: [OrbitBody]
    public private(set) var score: Int
    public private(set) var bestScore: Int
    public private(set) var combo: Int
    public private(set) var elapsed: Double
    public private(set) var isNewBest: Bool
    public private(set) var events: [GameEvent]

    private var generator: SeededGenerator
    private var spawnAccumulator: Double
    private var nextBodyID: Int
    private var bestAtRunStart: Int

    public init(config: GameConfig = .standard, seed: UInt64 = 1, bestScore: Int = 0) {
        let best = max(0, bestScore)
        self.config = config
        self.seed = seed
        self.generator = SeededGenerator(seed: seed)
        self.phase = .ready
        self.player = PlayerCraft(angle: .pi / 2, direction: 1, isSteering: false)
        self.bodies = []
        self.score = 0
        self.bestScore = best
        self.combo = 0
        self.elapsed = 0
        self.isNewBest = false
        self.events = []
        self.spawnAccumulator = 0
        self.nextBodyID = 1
        self.bestAtRunStart = best
    }

    public func points(forCombo combo: Int) -> Int {
        guard combo > 0 else { return 0 }
        return config.shardScore + config.comboBonus * (combo - 1)
    }

    /// `1` at the start of a run, then climbs by `difficultyStep` each `difficultyPeriod` until `maxSpeedMultiplier`.
    public func speedMultiplier(at time: Double) -> Double {
        guard config.difficultyPeriod > 0, time.isFinite else { return 1 }
        let steps = max(0, time) / config.difficultyPeriod
        let scaled = 1 + steps * config.difficultyStep
        return min(config.maxSpeedMultiplier, max(0, scaled))
    }

    public mutating func start() {
        guard phase == .ready else { return }
        beginRun()
    }

    public mutating func pause() {
        guard phase == .playing else { return }
        phase = .paused
        player.isSteering = false
    }

    public mutating func resume() {
        guard phase == .paused else { return }
        phase = .playing
    }

    /// Starts a new run on the next deterministic seed. The best score is kept.
    public mutating func restart() {
        let nextSeed = generator.next()
        let preservedBest = bestScore
        let preservedConfig = config
        self = GameSession(config: preservedConfig, seed: nextSeed, bestScore: preservedBest)
        beginRun()
    }

    public mutating func flip() {
        guard phase == .playing else { return }
        player.direction = player.direction >= 0 ? -1 : 1
        player.isSteering = false
    }

    public mutating func steer(to angle: Double) {
        guard phase == .playing, angle.isFinite else { return }
        player.angle = Angle.wrap(angle)
        player.isSteering = true
    }

    public mutating func releaseSteer() {
        guard phase == .playing else { return }
        player.isSteering = false
    }

    public mutating func placePlayer(angle: Double) {
        guard angle.isFinite else { return }
        player.angle = Angle.wrap(angle)
        player.isSteering = false
    }

    public mutating func insert(_ body: OrbitBody) {
        nextBodyID = max(nextBodyID, body.id + 1)
        bodies.append(body)
    }

    public mutating func tick(deltaTime: Double) {
        events = []
        guard phase == .playing else { return }
        let dt = clampedDelta(deltaTime)
        guard dt > 0 else { return }

        let multiplier = speedMultiplier(at: elapsed)
        advancePlayer(dt: dt, multiplier: multiplier)
        spawn(dt: dt, multiplier: multiplier)
        let step = config.inboundSpeed * multiplier * dt
        advanceBodies(step: step)
        resolveContacts(step: step)
        if phase == .playing {
            elapsed += dt
        }
    }

    private func clampedDelta(_ deltaTime: Double) -> Double {
        guard deltaTime.isFinite, deltaTime > 0 else { return 0 }
        return min(deltaTime, config.maxDelta)
    }

    private mutating func beginRun() {
        phase = .playing
        player = PlayerCraft(angle: .pi / 2, direction: 1, isSteering: false)
        bodies = []
        score = 0
        combo = 0
        elapsed = 0
        spawnAccumulator = 0
        events = []
        isNewBest = false
        bestAtRunStart = bestScore
    }

    private mutating func advancePlayer(dt: Double, multiplier: Double) {
        guard !player.isSteering else { return }
        let direction = player.direction >= 0 ? 1.0 : -1.0
        player.direction = direction > 0 ? 1 : -1
        player.angle = Angle.wrap(player.angle + config.angularSpeed * multiplier * direction * dt)
    }

    private mutating func spawn(dt: Double, multiplier: Double) {
        let interval = max(0.05, config.spawnInterval / max(multiplier, 0.0001))
        spawnAccumulator += dt
        var spawned = 0
        while spawnAccumulator >= interval && spawned < 4 {
            spawnAccumulator -= interval
            spawnBody()
            spawned += 1
        }
        if spawnAccumulator > interval * 2 {
            spawnAccumulator = 0
        }
    }

    private mutating func spawnBody() {
        var angle = Angle.wrap(generator.nextUnitInterval() * Angle.tau)
        if config.minimumSpawnGap > 0, Angle.separation(angle, player.angle) < config.minimumSpawnGap {
            angle = Angle.wrap(angle + .pi)
        }
        let kind: BodyKind
        if elapsed < config.graceDuration {
            kind = .shard
        } else if generator.nextUnitInterval() < config.hazardChance {
            kind = .hazard
        } else {
            kind = .shard
        }
        bodies.append(OrbitBody(id: nextBodyID, angle: angle, radius: config.spawnRadius, kind: kind))
        nextBodyID += 1
    }

    private mutating func advanceBodies(step: Double) {
        guard step != 0 else { return }
        for index in bodies.indices {
            bodies[index].radius -= step
        }
    }

    private mutating func resolveContacts(step: Double) {
        var kept: [OrbitBody] = []
        kept.reserveCapacity(bodies.count)
        let outer = config.orbitRadius + config.catchBand
        let inner = config.orbitRadius - config.catchBand

        for body in bodies {
            guard phase == .playing else {
                kept.append(body)
                continue
            }

            let previous = body.radius + step
            let gap = Angle.separation(body.angle, player.angle)
            let inBand = abs(body.radius - config.orbitRadius) <= config.catchBand
            let tunneled = previous > outer && body.radius < inner
            if (inBand || tunneled) && gap <= config.catchAngle {
                switch body.kind {
                case .shard:
                    let points = awardShard()
                    events.append(.collected(id: body.id, points: points))
                case .hazard:
                    events.append(.crashed(id: body.id))
                    endRun()
                }
                continue
            }

            if body.radius < inner {
                switch body.kind {
                case .shard:
                    combo = 0
                    events.append(.missed(id: body.id))
                case .hazard:
                    events.append(.dodged(id: body.id))
                }
                continue
            }

            kept.append(body)
        }

        bodies = kept
    }

    private mutating func awardShard() -> Int {
        combo += 1
        let points = points(forCombo: combo)
        score += points
        if score > bestScore {
            bestScore = score
            isNewBest = true
        }
        return points
    }

    private mutating func endRun() {
        phase = .gameOver
        player.isSteering = false
        if score > bestAtRunStart {
            isNewBest = true
            bestScore = max(bestScore, score)
        } else {
            isNewBest = false
        }
    }
}
