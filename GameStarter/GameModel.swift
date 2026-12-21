import Foundation
import Observation
import GameCore

/// App-side owner of a `GameSession`. The simulation object is mutated in place so a
/// frame tick does not publish to SwiftUI. The HUD snapshot updates only when the
/// score, combo, best score, or phase changes.
@Observable
final class GameModel {
    final class Simulation {
        var session: GameSession

        init(session: GameSession) {
            self.session = session
        }
    }

    let simulation: Simulation
    private(set) var hud: HUDSnapshot
    private let defaults: UserDefaults
    private let key: String
    private var savedBest: Int

    init(session: GameSession? = nil, defaults: UserDefaults = .standard, key: String = ScoreStore.defaultsKey) {
        let storedBest = ScoreStore.load(defaults: defaults, key: key)
        let initial = session ?? GameSession(
            config: Self.launchConfig(),
            seed: Self.launchSeed(),
            bestScore: storedBest
        )
        simulation = Simulation(session: initial)
        hud = HUDSnapshot(session: initial)
        self.defaults = defaults
        self.key = key
        self.savedBest = initial.bestScore
        if initial.bestScore != storedBest {
            ScoreStore.save(initial.bestScore, defaults: defaults, key: key)
        }
    }

    func start() { update { $0.start() } }
    func pause() { update { $0.pause() } }
    func resume() { update { $0.resume() } }
    func restart() { update { $0.restart() } }
    func flip() { update { $0.flip() } }
    func steer(to angle: Double) { update { $0.steer(to: angle) } }
    func releaseSteer() { update { $0.releaseSteer() } }

    func tick(deltaTime: Double) {
        simulation.session.tick(deltaTime: deltaTime)
        publish()
    }

    private func update(_ change: (inout GameSession) -> Void) {
        change(&simulation.session)
        publish()
    }

    private func publish() {
        let next = HUDSnapshot(session: simulation.session)
        if next != hud {
            hud = next
        }
        let best = simulation.session.bestScore
        if best != savedBest {
            savedBest = best
            ScoreStore.save(best, defaults: defaults, key: key)
        }
    }

    private static func launchConfig() -> GameConfig {
        ProcessInfo.processInfo.arguments.contains("-UITesting") ? .uiTest : .standard
    }

    private static func launchSeed() -> UInt64 {
        if ProcessInfo.processInfo.arguments.contains("-UITesting") {
            return 42
        }
        return UInt64.random(in: 1...UInt64.max)
    }
}
