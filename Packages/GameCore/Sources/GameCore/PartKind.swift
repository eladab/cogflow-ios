import Foundation

public enum PartKind: String, CaseIterable, Equatable, Sendable, Codable {
    case motor
    case smallCog
    case largeCog
    case chain
    case conveyor2
    case conveyor3
    case chute
    case pipeStraight
    case pipeCorner
    case splitter
    case splitterWide
    case colorSorter
    case hopper
    case bin
    case wall

    public var isFixture: Bool {
        switch self {
        case .motor, .hopper, .bin, .wall: return true
        default: return false
        }
    }

    public var isCogLike: Bool {
        switch self {
        case .motor, .smallCog, .largeCog: return true
        default: return false
        }
    }

    /// Motors, cogs, and conveyors can be linked with a chain/belt.
    public var isBeltLinkable: Bool {
        isCogLike || isConveyor
    }

    public var isConveyor: Bool {
        self == .conveyor2 || self == .conveyor3
    }

    public var isGuide: Bool {
        switch self {
        case .chute, .pipeStraight, .pipeCorner, .splitter, .splitterWide, .colorSorter, .conveyor2, .conveyor3:
            return true
        default: return false
        }
    }

    public var isSolid: Bool {
        switch self {
        case .wall, .motor, .smallCog, .largeCog, .hopper:
            return true
        default: return false
        }
    }

    public var teeth: Int {
        switch self {
        case .largeCog: return 16
        default: return 8
        }
    }

    public var size: (width: Int, height: Int) {
        switch self {
        case .largeCog: return (2, 2)
        case .conveyor2: return (2, 1)
        case .conveyor3: return (3, 1)
        case .splitterWide: return (2, 1)
        case .chain: return (0, 0)
        default: return (1, 1)
        }
    }

    public var canRotate: Bool {
        switch self {
        case .chute, .pipeStraight, .pipeCorner, .colorSorter, .splitter, .splitterWide:
            return true
        default: return false
        }
    }

    public var displayName: String {
        switch self {
        case .motor: return "Motor"
        case .smallCog: return "Small Cog"
        case .largeCog: return "Large Cog"
        case .chain: return "Chain"
        case .conveyor2: return "Belt 2"
        case .conveyor3: return "Belt 3"
        case .chute: return "Chute"
        case .pipeStraight: return "Pipe"
        case .pipeCorner: return "Elbow"
        case .splitter: return "Splitter"
        case .splitterWide: return "Wide Split"
        case .colorSorter: return "Sorter"
        case .hopper: return "Hopper"
        case .bin: return "Bin"
        case .wall: return "Wall"
        }
    }

    /// Compact first-run copy for the tray. Keep to one readable line.
    public var usageHint: String {
        switch self {
        case .motor: return "Motor: power source — mesh a cog beside it or chain it to a cog or belt"
        case .smallCog: return "Small Cog: place beside a motor or powered cog to mesh and spin"
        case .largeCog: return "Large Cog: 2×2 gear that halves RPM — mesh it like a small cog"
        case .chain: return "Chain: tap two motors, cogs, or belts to link power"
        case .conveyor2: return "Belt 2: needs a spinning cog beside it or a chain, then carries marbles"
        case .conveyor3: return "Belt 3: needs a spinning cog beside it or a chain, then carries marbles"
        case .chute: return "Chute: catches marbles and slides them left/right — tap placed part to rotate"
        case .pipeStraight: return "Pipe: carries marbles straight — tap placed part to rotate"
        case .pipeCorner: return "Elbow: turns the marble stream — tap placed part to rotate"
        case .splitter: return "Splitter: divides the stream — tap placed part to cycle 50/50, 70/30, 30/70"
        case .splitterWide: return "Wide Split: two-cell splitter — tap placed part to cycle the ratio"
        case .colorSorter: return "Sorter: sends red one way and blue the other — tap to flip"
        case .hopper: return "Hopper: drops marbles when you tap RUN"
        case .bin: return "Bin: catch marbles here to fill the floor goal"
        case .wall: return "Wall: blocks marbles"
        }
    }

    public var defaultFacing: Facing {
        switch self {
        case .chute: return .east
        case .pipeStraight: return .south
        case .pipeCorner: return .east
        case .colorSorter: return .east
        default: return .south
        }
    }
}

public enum SplitRatio: Int, CaseIterable, Equatable, Sendable, Codable {
    case even = 0
    case seventyThirty = 1
    case thirtySeventy = 2

    public var leftShare: Double {
        switch self {
        case .even: return 0.5
        case .seventyThirty: return 0.7
        case .thirtySeventy: return 0.3
        }
    }

    public var label: String {
        switch self {
        case .even: return "50/50"
        case .seventyThirty: return "70/30"
        case .thirtySeventy: return "30/70"
        }
    }

    public mutating func cycle() {
        self = SplitRatio(rawValue: (rawValue + 1) % 3) ?? .even
    }

    /// Deterministic left/right choice from a running counter.
    public func sendsLeft(counter: Int) -> Bool {
        switch self {
        case .even:
            return counter % 2 == 0
        case .seventyThirty:
            return counter % 10 < 7
        case .thirtySeventy:
            return counter % 10 < 3
        }
    }
}

public enum MarbleColor: String, CaseIterable, Equatable, Sendable, Codable {
    case silver
    case red
    case blue
}

public struct PlacedPart: Equatable, Identifiable, Sendable {
    public let id: Int
    public var kind: PartKind
    public var origin: GridPoint
    public var facing: Facing
    public var split: SplitRatio
    public var isFixture: Bool

    public init(
        id: Int,
        kind: PartKind,
        origin: GridPoint,
        facing: Facing = .south,
        split: SplitRatio = .even,
        isFixture: Bool = false
    ) {
        self.id = id
        self.kind = kind
        self.origin = origin
        self.facing = facing
        self.split = split
        self.isFixture = isFixture || kind.isFixture
    }

    public var occupiedCells: [GridPoint] {
        let size = kind.size
        var cells: [GridPoint] = []
        cells.reserveCapacity(size.width * size.height)
        for dy in 0..<size.height {
            for dx in 0..<size.width {
                cells.append(origin.offset(dx, dy))
            }
        }
        return cells
    }

    public var center: (x: Double, y: Double) {
        let size = kind.size
        return (Double(origin.x) + Double(size.width) / 2.0, Double(origin.y) + Double(size.height) / 2.0)
    }
}

public struct ChainLink: Equatable, Hashable, Sendable {
    public var cogA: Int
    public var cogB: Int

    public init(_ a: Int, _ b: Int) {
        if a < b {
            cogA = a
            cogB = b
        } else {
            cogA = b
            cogB = a
        }
    }
}

public struct FixtureSpec: Equatable, Sendable {
    public var kind: PartKind
    public var origin: GridPoint
    public var facing: Facing
    public var split: SplitRatio

    public init(kind: PartKind, origin: GridPoint, facing: Facing = .south, split: SplitRatio = .even) {
        self.kind = kind
        self.origin = origin
        self.facing = facing
        self.split = split
    }
}

public struct TrayItem: Equatable, Sendable {
    public var kind: PartKind
    public var count: Int

    public init(_ kind: PartKind, _ count: Int) {
        self.kind = kind
        self.count = count
    }
}
