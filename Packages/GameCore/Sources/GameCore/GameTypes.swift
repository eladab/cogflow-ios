import Foundation

public enum PlayPhase: String, Codable, Equatable, Sendable, CaseIterable {
    case ready
    case playing
    case paused
    case gameOver
}

public enum BodyKind: String, Codable, Equatable, Sendable {
    case shard
    case hazard
}

public struct PlayerCraft: Equatable, Sendable {
    public var angle: Double
    public var direction: Int
    public var isSteering: Bool

    public init(angle: Double, direction: Int, isSteering: Bool) {
        self.angle = angle
        self.direction = direction
        self.isSteering = isSteering
    }
}

public struct OrbitBody: Equatable, Sendable, Identifiable {
    public let id: Int
    public var angle: Double
    public var radius: Double
    public let kind: BodyKind

    public init(id: Int, angle: Double, radius: Double, kind: BodyKind) {
        self.id = id
        self.angle = angle
        self.radius = radius
        self.kind = kind
    }
}

public enum GameEvent: Equatable, Sendable {
    case collected(id: Int, points: Int)
    case missed(id: Int)
    case dodged(id: Int)
    case crashed(id: Int)
}

/// The fields the SwiftUI HUD reads. The scene reads `GameSession` directly so a
/// 60 fps tick does not have to publish a new value every frame.
public struct HUDSnapshot: Equatable, Sendable {
    public var phase: PlayPhase
    public var score: Int
    public var bestScore: Int
    public var combo: Int
    public var isNewBest: Bool

    public init(phase: PlayPhase, score: Int, bestScore: Int, combo: Int, isNewBest: Bool) {
        self.phase = phase
        self.score = score
        self.bestScore = bestScore
        self.combo = combo
        self.isNewBest = isNewBest
    }

    public init(session: GameSession) {
        self.init(
            phase: session.phase,
            score: session.score,
            bestScore: session.bestScore,
            combo: session.combo,
            isNewBest: session.isNewBest
        )
    }
}
