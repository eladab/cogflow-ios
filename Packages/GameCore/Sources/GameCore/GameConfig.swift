import Foundation

/// Tunables for the sample orbit game. Copy `standard` and edit it to change the feel,
/// or build a different game around `GameSession`'s phase and score types.
public struct GameConfig: Equatable, Sendable {
    public var orbitRadius: Double
    public var angularSpeed: Double
    public var spawnInterval: Double
    public var spawnRadius: Double
    public var inboundSpeed: Double
    public var catchBand: Double
    public var catchAngle: Double
    public var hazardChance: Double
    public var shardScore: Int
    public var comboBonus: Int
    public var maxDelta: Double
    public var graceDuration: Double
    public var minimumSpawnGap: Double
    public var difficultyPeriod: Double
    public var difficultyStep: Double
    public var maxSpeedMultiplier: Double

    public init(
        orbitRadius: Double = 148,
        angularSpeed: Double = 1.55,
        spawnInterval: Double = 1.05,
        spawnRadius: Double = 340,
        inboundSpeed: Double = 86,
        catchBand: Double = 24,
        catchAngle: Double = 0.42,
        hazardChance: Double = 0.36,
        shardScore: Int = 10,
        comboBonus: Int = 5,
        maxDelta: Double = 1.0 / 20.0,
        graceDuration: Double = 1.6,
        minimumSpawnGap: Double = 0.7,
        difficultyPeriod: Double = 12,
        difficultyStep: Double = 0.22,
        maxSpeedMultiplier: Double = 1.9
    ) {
        self.orbitRadius = orbitRadius
        self.angularSpeed = angularSpeed
        self.spawnInterval = max(0.05, spawnInterval)
        self.spawnRadius = spawnRadius
        self.inboundSpeed = inboundSpeed
        self.catchBand = catchBand
        self.catchAngle = catchAngle
        self.hazardChance = min(1, max(0, hazardChance))
        self.shardScore = max(0, shardScore)
        self.comboBonus = comboBonus
        self.maxDelta = max(0, maxDelta)
        self.graceDuration = max(0, graceDuration)
        self.minimumSpawnGap = max(0, minimumSpawnGap)
        self.difficultyPeriod = difficultyPeriod
        self.difficultyStep = difficultyStep
        self.maxSpeedMultiplier = max(1, maxSpeedMultiplier)
    }

    public static let standard = GameConfig()

    /// Slow, hazard-free rules so UI tests can start, pause, and restart without dying.
    public static let uiTest = GameConfig(
        angularSpeed: 0.4,
        spawnInterval: 30,
        inboundSpeed: 12,
        hazardChance: 0,
        graceDuration: 600,
        difficultyStep: 0
    )
}
