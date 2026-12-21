import Foundation

public struct CogSpin: Equatable, Sendable {
    public var partID: Int
    /// `+1` clockwise, `-1` counter-clockwise.
    public var direction: Int
    public var rpm: Double
    public var jammed: Bool

    public init(partID: Int, direction: Int, rpm: Double, jammed: Bool) {
        self.partID = partID
        self.direction = direction
        self.rpm = rpm
        self.jammed = jammed
    }
}

public struct ConveyorPower: Equatable, Sendable {
    public var partID: Int
    public var powered: Bool
    /// `+1` right, `-1` left.
    public var direction: Int
    public var rpm: Double
    public var jammed: Bool

    public init(partID: Int, powered: Bool, direction: Int, rpm: Double, jammed: Bool) {
        self.partID = partID
        self.powered = powered
        self.direction = direction
        self.rpm = rpm
        self.jammed = jammed
    }
}

public struct PowerState: Equatable, Sendable {
    public var spins: [Int: CogSpin]
    public var conveyors: [Int: ConveyorPower]
    public var jammedPartIDs: Set<Int>
    public var hasJam: Bool

    public init(
        spins: [Int: CogSpin] = [:],
        conveyors: [Int: ConveyorPower] = [:],
        jammedPartIDs: Set<Int> = [],
        hasJam: Bool = false
    ) {
        self.spins = spins
        self.conveyors = conveyors
        self.jammedPartIDs = jammedPartIDs
        self.hasJam = hasJam
    }

    public static let empty = PowerState()

    public func spin(for partID: Int) -> CogSpin? {
        spins[partID]
    }

    public func conveyor(for partID: Int) -> ConveyorPower? {
        conveyors[partID]
    }
}

public enum PowerNetwork {
    public static let motorRPM = 60.0
    public static let motorDirection = 1
    private static let rpmEpsilon = 0.05

    public static func solve(_ board: Board) -> PowerState {
        let cogs = board.cogLikeParts()
        guard !cogs.isEmpty else { return .empty }

        var adjacency: [Int: [DriveEdge]] = [:]
        for cog in cogs {
            adjacency[cog.id] = []
        }

        for (a, b) in board.meshingPairs() {
            adjacency[a.id, default: []].append(DriveEdge(other: b.id, reversed: true, fromTeeth: a.kind.teeth, toTeeth: b.kind.teeth))
            adjacency[b.id, default: []].append(DriveEdge(other: a.id, reversed: true, fromTeeth: b.kind.teeth, toTeeth: a.kind.teeth))
        }

        let cogByID = Dictionary(uniqueKeysWithValues: cogs.map { ($0.id, $0) })
        for link in board.chains {
            guard let a = cogByID[link.cogA], let b = cogByID[link.cogB] else { continue }
            adjacency[a.id, default: []].append(DriveEdge(other: b.id, reversed: false, fromTeeth: a.kind.teeth, toTeeth: b.kind.teeth))
            adjacency[b.id, default: []].append(DriveEdge(other: a.id, reversed: false, fromTeeth: b.kind.teeth, toTeeth: a.kind.teeth))
        }

        var assigned: [Int: (direction: Int, rpm: Double)] = [:]
        var jammed: Set<Int> = []
        var visited: Set<Int> = []

        let motors = cogs.filter { $0.kind == .motor }
        for motor in motors {
            if visited.contains(motor.id) { continue }
            let component = walkComponent(start: motor.id, adjacency: adjacency)
            visited.formUnion(component)

            var local: [Int: (direction: Int, rpm: Double)] = [:]
            var conflict = false
            var queue: [Int] = []

            for id in component {
                if cogByID[id]?.kind == .motor {
                    if let existing = local[id] {
                        if existing.direction != motorDirection || abs(existing.rpm - motorRPM) > rpmEpsilon {
                            conflict = true
                        }
                    } else {
                        local[id] = (motorDirection, motorRPM)
                        queue.append(id)
                    }
                }
            }

            var cursor = 0
            while cursor < queue.count {
                let currentID = queue[cursor]
                cursor += 1
                guard let current = local[currentID] else { continue }
                for edge in adjacency[currentID, default: []] {
                    let nextDirection = edge.reversed ? -current.direction : current.direction
                    let nextRPM = current.rpm * Double(edge.fromTeeth) / Double(max(edge.toTeeth, 1))
                    if let existing = local[edge.other] {
                        if existing.direction != nextDirection || abs(existing.rpm - nextRPM) > rpmEpsilon {
                            conflict = true
                        }
                    } else {
                        local[edge.other] = (nextDirection, nextRPM)
                        queue.append(edge.other)
                    }
                }
            }

            if conflict {
                jammed.formUnion(component)
                for id in component {
                    if let value = local[id] {
                        assigned[id] = value
                    }
                }
            } else {
                for (id, value) in local {
                    assigned[id] = value
                }
            }
        }

        var spins: [Int: CogSpin] = [:]
        for cog in cogs {
            if let value = assigned[cog.id] {
                let isJammed = jammed.contains(cog.id)
                spins[cog.id] = CogSpin(
                    partID: cog.id,
                    direction: value.direction,
                    rpm: isJammed ? 0 : value.rpm,
                    jammed: isJammed
                )
            } else {
                spins[cog.id] = CogSpin(partID: cog.id, direction: 0, rpm: 0, jammed: false)
            }
        }

        var conveyors: [Int: ConveyorPower] = [:]
        var jammedParts = jammed
        for part in board.parts where part.kind.isConveyor {
            let drive = conveyorDrive(part, board: board, spins: spins)
            conveyors[part.id] = drive
            if drive.jammed {
                jammedParts.insert(part.id)
            }
        }

        return PowerState(
            spins: spins,
            conveyors: conveyors,
            jammedPartIDs: jammedParts,
            hasJam: !jammedParts.isEmpty
        )
    }

    private static func conveyorDrive(_ conveyor: PlacedPart, board: Board, spins: [Int: CogSpin]) -> ConveyorPower {
        var votes: [(direction: Int, rpm: Double)] = []
        var sawJam = false
        var seenDrivers: Set<Int> = []

        func consider(driver: PlacedPart, beltDirection: Int) {
            guard seenDrivers.insert(driver.id).inserted else { return }
            guard let spin = spins[driver.id], spin.direction != 0 else { return }
            if spin.jammed {
                sawJam = true
                return
            }
            votes.append((beltDirection, spin.rpm))
        }

        for cell in conveyor.occupiedCells {
            let neighbors: [(GridPoint, Int)] = [
                (cell.offset(0, -1), -1), // cog above reverses relative to clockwise motor
                (cell.offset(0, 1), 1),
                (cell.offset(-1, 0), 1),
                (cell.offset(1, 0), -1)
            ]
            for (neighbor, sign) in neighbors {
                guard let part = board.part(at: neighbor), part.kind.isCogLike else { continue }
                consider(driver: part, beltDirection: sign * (spins[part.id]?.direction ?? 0))
            }
        }

        for link in board.chains where link.cogA == conveyor.id || link.cogB == conveyor.id {
            let otherID = link.cogA == conveyor.id ? link.cogB : link.cogA
            guard let other = board.part(id: otherID), other.kind.isCogLike else { continue }
            let direction = spins[other.id]?.direction ?? 0
            consider(driver: other, beltDirection: direction)
        }

        if sawJam && votes.isEmpty {
            return ConveyorPower(partID: conveyor.id, powered: false, direction: 0, rpm: 0, jammed: true)
        }
        guard let first = votes.first else {
            return ConveyorPower(partID: conveyor.id, powered: false, direction: 0, rpm: 0, jammed: false)
        }
        let disagree = votes.contains { $0.direction != first.direction }
        if disagree {
            return ConveyorPower(partID: conveyor.id, powered: false, direction: 0, rpm: 0, jammed: true)
        }
        return ConveyorPower(partID: conveyor.id, powered: true, direction: first.direction, rpm: first.rpm, jammed: false)
    }

    private static func walkComponent(start: Int, adjacency: [Int: [DriveEdge]]) -> Set<Int> {
        var seen: Set<Int> = [start]
        var stack = [start]
        while let current = stack.popLast() {
            for edge in adjacency[current, default: []] where !seen.contains(edge.other) {
                seen.insert(edge.other)
                stack.append(edge.other)
            }
        }
        return seen
    }
}

private struct DriveEdge {
    var other: Int
    var reversed: Bool
    var fromTeeth: Int
    var toTeeth: Int
}
