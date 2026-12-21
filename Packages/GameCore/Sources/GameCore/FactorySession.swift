import Foundation

public enum MachineMode: String, Equatable, Sendable {
    case edit
    case running
}

public struct FactoryHUD: Equatable, Sendable {
    public var levelID: Int
    public var levelName: String
    public var mode: MachineMode
    public var speed: Int
    public var hasJam: Bool
    public var win: WinSnapshot
    public var selectedPartID: Int?
    public var pendingChainCog: Int?
    public var tray: [PartKind: Int]
    public var marbleCount: Int

    public init(
        levelID: Int,
        levelName: String,
        mode: MachineMode,
        speed: Int,
        hasJam: Bool,
        win: WinSnapshot,
        selectedPartID: Int?,
        pendingChainCog: Int? = nil,
        tray: [PartKind: Int],
        marbleCount: Int
    ) {
        self.levelID = levelID
        self.levelName = levelName
        self.mode = mode
        self.speed = speed
        self.hasJam = hasJam
        self.win = win
        self.selectedPartID = selectedPartID
        self.pendingChainCog = pendingChainCog
        self.tray = tray
        self.marbleCount = marbleCount
    }
}

public struct FactorySession: Equatable, Sendable {
    public private(set) var level: LevelDefinition
    public private(set) var board: Board
    public private(set) var mode: MachineMode
    public private(set) var speed: Int
    public private(set) var power: PowerState
    public private(set) var sim: MarbleSim
    public private(set) var evaluator: WinEvaluator
    public private(set) var selectedPartID: Int?
    public private(set) var pendingChainCog: Int?
    public var seed: UInt64
    public var lastSolutionError: String = ""

    public init(level: LevelDefinition, seed: UInt64 = 1) {
        self.level = level
        self.board = level.makeBoard()
        self.mode = .edit
        self.speed = 1
        self.power = PowerNetwork.solve(board)
        self.sim = MarbleSim(level: level, board: board, seed: seed)
        self.evaluator = WinEvaluator(config: level.resolvedWinConfig(board: board))
        self.selectedPartID = nil
        self.pendingChainCog = nil
        self.seed = seed
    }

    public var hud: FactoryHUD {
        FactoryHUD(
            levelID: level.id,
            levelName: level.name,
            mode: mode,
            speed: speed,
            hasJam: power.hasJam,
            win: evaluator.evaluate(),
            selectedPartID: selectedPartID,
            pendingChainCog: pendingChainCog,
            tray: board.tray,
            marbleCount: sim.marbles.count
        )
    }

    public var marbles: [Marble] { sim.marbles }

    public mutating func load(_ level: LevelDefinition, seed: UInt64? = nil) {
        self = FactorySession(level: level, seed: seed ?? self.seed)
    }

    public mutating func resetLevel() {
        let preserved = level
        let preservedSeed = seed
        self = FactorySession(level: preserved, seed: preservedSeed)
    }

    public mutating func setSpeed(_ speed: Int) {
        self.speed = speed >= 2 ? 2 : 1
    }

    public mutating func toggleSpeed() {
        speed = speed == 1 ? 2 : 1
    }

    public mutating func setRunning(_ running: Bool) {
        if running {
            startMachine()
        } else {
            stopMachine()
        }
    }

    public mutating func toggleRun() {
        setRunning(mode != .running)
    }

    public mutating func startMachine() {
        mode = .running
        selectedPartID = nil
        pendingChainCog = nil
        power = PowerNetwork.solve(board)
        sim.reset(level: level, board: board, seed: seed)
        evaluator = WinEvaluator(config: level.resolvedWinConfig(board: board))
    }

    public mutating func stopMachine() {
        mode = .edit
        sim.reset(level: level, board: board, seed: seed)
        evaluator.reset()
        power = PowerNetwork.solve(board)
    }

    public mutating func tick(deltaTime: Double) {
        guard mode == .running else { return }
        let dt = (deltaTime.isFinite && deltaTime > 0 ? min(deltaTime, 1.0 / 20.0) : 0) * Double(speed)
        guard dt > 0 else { return }
        power = PowerNetwork.solve(board)
        let beforeDelivered = sim.delivered.count
        let beforeLost = sim.lost
        sim.tick(deltaTime: dt, board: board, power: power)
        if sim.delivered.count > beforeDelivered {
            for delivery in sim.delivered[beforeDelivered...] {
                evaluator.record(delivery)
            }
        }
        if sim.lost > beforeLost {
            for _ in 0..<(sim.lost - beforeLost) {
                evaluator.recordLost()
            }
        }
        _ = evaluator.tick(deltaTime: dt)
    }

    @discardableResult
    public mutating func place(_ kind: PartKind, origin: GridPoint, facing: Facing = .south, split: SplitRatio = .even) -> Bool {
        guard mode == .edit else { return false }
        switch board.place(kind, origin: origin, facing: facing, split: split) {
        case .success(let part):
            selectedPartID = part.id
            power = PowerNetwork.solve(board)
            return true
        case .failure:
            return false
        }
    }

    @discardableResult
    public mutating func tapPart(at point: GridPoint) -> Bool {
        guard mode == .edit else { return false }
        guard let part = board.part(at: point) else {
            selectedPartID = nil
            pendingChainCog = nil
            return false
        }
        if part.kind.isBeltLinkable, pendingChainCog != nil {
            return finishChain(on: part.id)
        }
        selectedPartID = part.id
        return true
    }

    @discardableResult
    public mutating func rotateSelected() -> Bool {
        guard mode == .edit, let id = selectedPartID else { return false }
        let rotated = board.rotate(id: id)
        if rotated {
            power = PowerNetwork.solve(board)
        }
        return rotated
    }

    @discardableResult
    public mutating func movePart(id: Int, to origin: GridPoint) -> Bool {
        guard mode == .edit else { return false }
        let moved = board.move(id: id, to: origin)
        if moved {
            selectedPartID = id
            power = PowerNetwork.solve(board)
        }
        return moved
    }

    public mutating func selectPart(id: Int?) {
        selectedPartID = id
    }

    @discardableResult
    public mutating func removeSelected() -> Bool {
        guard mode == .edit, let id = selectedPartID else { return false }
        let removed = board.remove(id: id)
        if removed {
            selectedPartID = nil
            pendingChainCog = nil
            power = PowerNetwork.solve(board)
        }
        return removed
    }

    public mutating func beginChain() {
        guard mode == .edit else { return }
        pendingChainCog = nil
    }

    @discardableResult
    public mutating func tapCogForChain(at point: GridPoint) -> Bool {
        guard mode == .edit, let part = board.part(at: point), part.kind.isBeltLinkable else { return false }
        if let first = pendingChainCog {
            return finishChain(on: part.id) && first != part.id
        }
        pendingChainCog = part.id
        selectedPartID = part.id
        return true
    }

    @discardableResult
    public mutating func applySolution() -> Bool {
        guard mode == .edit else { return false }
        for step in level.solutionPlaces {
            if case .failure(let error) = board.place(step.kind, origin: step.origin, facing: step.facing, split: step.split) {
                lastSolutionError = "\(step.kind) at \(step.origin) \(error) remaining=\(board.remaining(step.kind))"
                return false
            }
        }
        for chain in level.solutionChains {
            guard let a = board.part(at: chain.a), let b = board.part(at: chain.b) else { return false }
            if case .failure = board.addChain(a.id, b.id) {
                return false
            }
        }
        power = PowerNetwork.solve(board)
        return true
    }

    private mutating func finishChain(on cogID: Int) -> Bool {
        guard let first = pendingChainCog else { return false }
        pendingChainCog = nil
        switch board.addChain(first, cogID) {
        case .success:
            power = PowerNetwork.solve(board)
            return true
        case .failure:
            return false
        }
    }
}
