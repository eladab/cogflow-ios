import Foundation

public struct BinTargetSpec: Equatable, Sendable {
    public var binIndex: Int
    public var title: String
    public var metric: BinMetric

    public init(binIndex: Int, title: String, metric: BinMetric) {
        self.binIndex = binIndex
        self.title = title
        self.metric = metric
    }
}

public struct SolutionPlace: Equatable, Sendable {
    public var kind: PartKind
    public var origin: GridPoint
    public var facing: Facing
    public var split: SplitRatio

    public init(_ kind: PartKind, _ x: Int, _ y: Int, facing: Facing = .south, split: SplitRatio = .even) {
        self.kind = kind
        self.origin = GridPoint(x, y)
        self.facing = facing
        self.split = split
    }
}

public struct SolutionChain: Equatable, Sendable {
    public var a: GridPoint
    public var b: GridPoint

    public init(_ ax: Int, _ ay: Int, _ bx: Int, _ by: Int) {
        self.a = GridPoint(ax, ay)
        self.b = GridPoint(bx, by)
    }
}

public struct LevelDefinition: Equatable, Sendable, Identifiable {
    public var id: Int
    public var name: String
    public var blurb: String
    public var fixtures: [FixtureSpec]
    public var tray: [TrayItem]
    public var hoppers: [HopperConfig]
    public var binTargets: [BinTargetSpec]
    public var windowSize: Int
    public var minimumWindow: Int
    public var minimumThroughput: Double
    public var holdDuration: Double
    public var solutionPlaces: [SolutionPlace]
    public var solutionChains: [SolutionChain]
    public var tutorialHint: String
    public var hintOrigins: [GridPoint]

    public init(
        id: Int,
        name: String,
        blurb: String,
        fixtures: [FixtureSpec],
        tray: [TrayItem],
        hoppers: [HopperConfig],
        binTargets: [BinTargetSpec],
        windowSize: Int = 24,
        minimumWindow: Int = 10,
        minimumThroughput: Double = 1.0,
        holdDuration: Double = 4.0,
        tutorialHint: String = "",
        hintOrigins: [GridPoint] = [],
        solutionPlaces: [SolutionPlace] = [],
        solutionChains: [SolutionChain] = []
    ) {
        self.id = id
        self.name = name
        self.blurb = blurb
        self.fixtures = fixtures
        self.tray = tray
        self.hoppers = hoppers
        self.binTargets = binTargets
        self.windowSize = windowSize
        self.minimumWindow = minimumWindow
        self.minimumThroughput = minimumThroughput
        self.holdDuration = holdDuration
        self.solutionPlaces = solutionPlaces
        self.solutionChains = solutionChains
        self.tutorialHint = tutorialHint.isEmpty ? blurb : tutorialHint
        self.hintOrigins = hintOrigins
    }

    public func makeBoard() -> Board {
        Board(fixtures: fixtures, tray: tray)
    }

    public func resolvedWinConfig(board: Board) -> WinConfig {
        let bins = board.parts.filter { $0.kind == .bin }
        let targets = binTargets.compactMap { spec -> BinTarget? in
            guard spec.binIndex >= 0, spec.binIndex < bins.count else { return nil }
            return BinTarget(binID: bins[spec.binIndex].id, title: spec.title, metric: spec.metric)
        }
        return WinConfig(
            targets: targets,
            windowSize: windowSize,
            minimumWindow: minimumWindow,
            minimumThroughput: minimumThroughput,
            holdDuration: holdDuration
        )
    }
}

public enum LevelCatalog {
    public static let all: [LevelDefinition] = [
        firstPour,
        gearTrain,
        chainDrive,
        fiftyFifty,
        unevenSplit,
        colorSort,
        reverseFlow,
        grandFoundry
    ]

    public static func level(id: Int) -> LevelDefinition? {
        all.first { $0.id == id }
    }

    public static let firstPour = LevelDefinition(
        id: 1,
        name: "First Pour",
        blurb: "Drop a silver stream through chutes and pipes into the bin.",
        fixtures: [
            FixtureSpec(kind: .hopper, origin: GridPoint(2, 0)),
            FixtureSpec(kind: .bin, origin: GridPoint(5, 11)),
            FixtureSpec(kind: .wall, origin: GridPoint(2, 4)),
            FixtureSpec(kind: .wall, origin: GridPoint(3, 4)),
            FixtureSpec(kind: .wall, origin: GridPoint(1, 4)),
            FixtureSpec(kind: .wall, origin: GridPoint(4, 11)),
            FixtureSpec(kind: .wall, origin: GridPoint(6, 11))
        ],
        tray: [
            TrayItem(.chute, 4),
            TrayItem(.pipeStraight, 14),
            TrayItem(.pipeCorner, 6)
        ],
        hoppers: [HopperConfig(fixtureIndex: 0, rate: 3.2, mix: [.silver: 1])],
        binTargets: [
            BinTargetSpec(binIndex: 0, title: "Pour", metric: .flowShare(min: 0.82, max: 1.0))
        ],
        tutorialHint: "Place a chute under the hopper, tap it to aim, pipe into the bin, then RUN.",
        hintOrigins: [GridPoint(2, 1), GridPoint(5, 10)],
        solutionPlaces: [
            SolutionPlace(.chute, 2, 1, facing: .east),
            SolutionPlace(.pipeStraight, 3, 1, facing: .east),
            SolutionPlace(.pipeCorner, 4, 1, facing: .south),
            SolutionPlace(.pipeStraight, 4, 2, facing: .south),
            SolutionPlace(.pipeStraight, 4, 3, facing: .south),
            SolutionPlace(.pipeCorner, 4, 4, facing: .north),
            SolutionPlace(.pipeCorner, 5, 4, facing: .east),
            SolutionPlace(.pipeStraight, 5, 5, facing: .south),
            SolutionPlace(.pipeStraight, 5, 6, facing: .south),
            SolutionPlace(.pipeStraight, 5, 7, facing: .south),
            SolutionPlace(.pipeStraight, 5, 8, facing: .south),
            SolutionPlace(.pipeStraight, 5, 9, facing: .south),
            SolutionPlace(.pipeStraight, 5, 10, facing: .south)
        ]
    )

    public static let gearTrain = LevelDefinition(
        id: 2,
        name: "Gear Train",
        blurb: "Mesh cogs from the motor to a conveyor. Each mesh reverses spin.",
        fixtures: [
            FixtureSpec(kind: .hopper, origin: GridPoint(1, 0)),
            FixtureSpec(kind: .motor, origin: GridPoint(1, 9)),
            FixtureSpec(kind: .bin, origin: GridPoint(4, 11)),
            FixtureSpec(kind: .wall, origin: GridPoint(0, 7)),
            FixtureSpec(kind: .wall, origin: GridPoint(3, 11)),
            FixtureSpec(kind: .wall, origin: GridPoint(5, 11)),
            FixtureSpec(kind: .wall, origin: GridPoint(1, 10))
        ],
        tray: [
            TrayItem(.smallCog, 4),
            TrayItem(.largeCog, 1),
            TrayItem(.conveyor2, 1),
            TrayItem(.conveyor3, 1),
            TrayItem(.pipeStraight, 12),
            TrayItem(.chute, 2)
        ],
        hoppers: [HopperConfig(fixtureIndex: 0, rate: 3.0, mix: [.silver: 1])],
        binTargets: [
            BinTargetSpec(binIndex: 0, title: "Cast", metric: .flowShare(min: 0.8, max: 1.0))
        ],
        tutorialHint: "Mesh cogs from the motor, set a belt beside a spinning cog, then RUN.",
        hintOrigins: [GridPoint(1, 8), GridPoint(1, 6)],
        solutionPlaces: [
            SolutionPlace(.pipeStraight, 1, 1),
            SolutionPlace(.pipeStraight, 1, 2),
            SolutionPlace(.pipeStraight, 1, 3),
            SolutionPlace(.pipeStraight, 1, 4),
            SolutionPlace(.pipeStraight, 1, 5),
            SolutionPlace(.smallCog, 1, 8),
            SolutionPlace(.smallCog, 1, 7),
            SolutionPlace(.conveyor3, 1, 6),
            SolutionPlace(.pipeStraight, 4, 7),
            SolutionPlace(.pipeStraight, 4, 8),
            SolutionPlace(.pipeStraight, 4, 9),
            SolutionPlace(.pipeStraight, 4, 10)
        ]
    )

    public static let chainDrive = LevelDefinition(
        id: 3,
        name: "Chain Drive",
        blurb: "Span the gap with a chain so the far cog can drive the belt.",
        fixtures: [
            FixtureSpec(kind: .hopper, origin: GridPoint(5, 0)),
            FixtureSpec(kind: .motor, origin: GridPoint(0, 8)),
            FixtureSpec(kind: .bin, origin: GridPoint(6, 11)),
            FixtureSpec(kind: .wall, origin: GridPoint(2, 6)),
            FixtureSpec(kind: .wall, origin: GridPoint(2, 7)),
            FixtureSpec(kind: .wall, origin: GridPoint(2, 8)),
            FixtureSpec(kind: .wall, origin: GridPoint(5, 11)),
            FixtureSpec(kind: .wall, origin: GridPoint(7, 11))
        ],
        tray: [
            TrayItem(.smallCog, 4),
            TrayItem(.chain, 2),
            TrayItem(.conveyor2, 1),
            TrayItem(.conveyor3, 1),
            TrayItem(.pipeStraight, 12),
            TrayItem(.chute, 2),
            TrayItem(.pipeCorner, 2)
        ],
        hoppers: [HopperConfig(fixtureIndex: 0, rate: 3.0, mix: [.silver: 1])],
        binTargets: [
            BinTargetSpec(binIndex: 0, title: "Far Bin", metric: .flowShare(min: 0.8, max: 1.0))
        ],
        tutorialHint: "Select Chain, tap the near cog, then tap the far cog or belt to link power.",
        hintOrigins: [GridPoint(1, 7), GridPoint(5, 7)],
        solutionPlaces: [
            SolutionPlace(.pipeStraight, 5, 1),
            SolutionPlace(.pipeStraight, 5, 2),
            SolutionPlace(.pipeStraight, 5, 3),
            SolutionPlace(.pipeStraight, 5, 4),
            SolutionPlace(.pipeStraight, 5, 5),
            SolutionPlace(.smallCog, 0, 7),
            SolutionPlace(.smallCog, 1, 7),
            SolutionPlace(.smallCog, 5, 7),
            SolutionPlace(.conveyor2, 5, 6),
            SolutionPlace(.pipeStraight, 6, 7),
            SolutionPlace(.pipeStraight, 6, 8),
            SolutionPlace(.pipeStraight, 6, 9),
            SolutionPlace(.pipeStraight, 6, 10)
        ],
        solutionChains: [
            SolutionChain(1, 7, 5, 7)
        ]
    )

    public static let fiftyFifty = splitLevel(
        id: 4,
        name: "Fifty-Fifty",
        blurb: "Split one pour evenly into the left and right bins.",
        split: .even,
        left: (0.38, 0.62, "Left 50%"),
        right: (0.38, 0.62, "Right 50%")
    )

    public static let unevenSplit = splitLevel(
        id: 5,
        name: "Uneven Split",
        blurb: "Tap the splitter until the ratio reads 70/30.",
        split: .seventyThirty,
        left: (0.58, 0.82, "Left 70%"),
        right: (0.18, 0.42, "Right 30%")
    )

    public static let colorSort = LevelDefinition(
        id: 6,
        name: "Color Sort",
        blurb: "Send red marbles one way and blue marbles the other, at 90% purity.",
        fixtures: splitFixtures(),
        tray: [
            TrayItem(.colorSorter, 1),
            TrayItem(.pipeStraight, 20),
            TrayItem(.pipeCorner, 8),
            TrayItem(.chute, 4)
        ],
        hoppers: [HopperConfig(fixtureIndex: 0, rate: 3.4, mix: [.red: 0.5, .blue: 0.5])],
        binTargets: [
            BinTargetSpec(binIndex: 0, title: "Blue 90%", metric: .colorAccuracy(.blue, min: 0.9)),
            BinTargetSpec(binIndex: 1, title: "Red 90%", metric: .colorAccuracy(.red, min: 0.9))
        ],
        tutorialHint: "Place the sorter in the stream. Red and blue leave opposite sides — tap to flip.",
        hintOrigins: [GridPoint(3, 3)],
        solutionPlaces: splitPath(kind: .colorSorter, split: .even, facing: .east)
    )

    public static let reverseFlow = LevelDefinition(
        id: 7,
        name: "Reverse Flow",
        blurb: "Use an extra mesh to reverse the belt, then split around the walls.",
        fixtures: [
            FixtureSpec(kind: .hopper, origin: GridPoint(5, 0)),
            FixtureSpec(kind: .motor, origin: GridPoint(6, 9)),
            FixtureSpec(kind: .bin, origin: GridPoint(2, 11)),
            FixtureSpec(kind: .bin, origin: GridPoint(6, 11)),
            FixtureSpec(kind: .wall, origin: GridPoint(3, 9)),
            FixtureSpec(kind: .wall, origin: GridPoint(5, 8)),
            FixtureSpec(kind: .wall, origin: GridPoint(0, 11)),
            FixtureSpec(kind: .wall, origin: GridPoint(1, 11)),
            FixtureSpec(kind: .wall, origin: GridPoint(5, 11)),
            FixtureSpec(kind: .wall, origin: GridPoint(7, 11))
        ],
        tray: [
            TrayItem(.smallCog, 4),
            TrayItem(.conveyor3, 1),
            TrayItem(.splitter, 1),
            TrayItem(.pipeStraight, 16),
            TrayItem(.pipeCorner, 8),
            TrayItem(.chute, 3)
        ],
        hoppers: [HopperConfig(fixtureIndex: 0, rate: 3.4, mix: [.silver: 1])],
        binTargets: [
            BinTargetSpec(binIndex: 0, title: "Left 50%", metric: .flowShare(min: 0.36, max: 0.64)),
            BinTargetSpec(binIndex: 1, title: "Right 50%", metric: .flowShare(min: 0.36, max: 0.64))
        ],
        tutorialHint: "Add an extra mesh to reverse the belt, then split around the walls.",
        hintOrigins: [GridPoint(6, 8), GridPoint(3, 6)],
        solutionPlaces: [
            SolutionPlace(.pipeStraight, 5, 1),
            SolutionPlace(.pipeStraight, 5, 2),
            SolutionPlace(.pipeStraight, 5, 3),
            SolutionPlace(.pipeStraight, 5, 4),
            SolutionPlace(.pipeStraight, 5, 5),
            SolutionPlace(.smallCog, 6, 8),
            SolutionPlace(.smallCog, 6, 7),
            SolutionPlace(.smallCog, 5, 7),
            SolutionPlace(.conveyor3, 3, 6),
            SolutionPlace(.splitter, 3, 7, split: .even),
            SolutionPlace(.pipeCorner, 2, 7, facing: .east),
            SolutionPlace(.pipeStraight, 2, 8),
            SolutionPlace(.pipeStraight, 2, 9),
            SolutionPlace(.pipeStraight, 2, 10),
            SolutionPlace(.pipeCorner, 4, 7, facing: .south),
            SolutionPlace(.pipeStraight, 4, 8),
            SolutionPlace(.pipeStraight, 4, 9),
            SolutionPlace(.pipeCorner, 4, 10, facing: .north),
            SolutionPlace(.pipeStraight, 5, 10, facing: .east),
            SolutionPlace(.pipeCorner, 6, 10, facing: .south)
        ]
    )

    public static let grandFoundry = LevelDefinition(
        id: 8,
        name: "Grand Foundry",
        blurb: "Chain the drive, sort the colors, and balance both bins.",
        fixtures: [
            FixtureSpec(kind: .hopper, origin: GridPoint(1, 0)),
            FixtureSpec(kind: .motor, origin: GridPoint(0, 9)),
            FixtureSpec(kind: .bin, origin: GridPoint(1, 11)),
            FixtureSpec(kind: .bin, origin: GridPoint(6, 11)),
            FixtureSpec(kind: .wall, origin: GridPoint(7, 8)),
            FixtureSpec(kind: .wall, origin: GridPoint(0, 11)),
            FixtureSpec(kind: .wall, origin: GridPoint(2, 11)),
            FixtureSpec(kind: .wall, origin: GridPoint(5, 11)),
            FixtureSpec(kind: .wall, origin: GridPoint(7, 11))
        ],
        tray: [
            TrayItem(.smallCog, 5),
            TrayItem(.chain, 1),
            TrayItem(.conveyor3, 1),
            TrayItem(.colorSorter, 1),
            TrayItem(.splitter, 1),
            TrayItem(.pipeStraight, 16),
            TrayItem(.pipeCorner, 8),
            TrayItem(.chute, 3)
        ],
        hoppers: [HopperConfig(fixtureIndex: 0, rate: 3.6, mix: [.red: 0.5, .blue: 0.5])],
        binTargets: [
            BinTargetSpec(binIndex: 0, title: "Blue 90%", metric: .colorAccuracy(.blue, min: 0.88)),
            BinTargetSpec(binIndex: 1, title: "Red 90%", metric: .colorAccuracy(.red, min: 0.88))
        ],
        tutorialHint: "Chain the drive, sort the colors, and hold both bins in the green.",
        hintOrigins: [GridPoint(0, 8), GridPoint(3, 6)],
        solutionPlaces: [
            SolutionPlace(.pipeStraight, 1, 1),
            SolutionPlace(.pipeStraight, 1, 2),
            SolutionPlace(.pipeStraight, 1, 3),
            SolutionPlace(.pipeStraight, 1, 4),
            SolutionPlace(.smallCog, 0, 8),
            SolutionPlace(.smallCog, 1, 8),
            SolutionPlace(.smallCog, 1, 7),
            SolutionPlace(.smallCog, 1, 6),
            SolutionPlace(.conveyor3, 1, 5),
            SolutionPlace(.colorSorter, 3, 6, facing: .east),
            SolutionPlace(.pipeCorner, 2, 6, facing: .east),
            SolutionPlace(.pipeStraight, 2, 7),
            SolutionPlace(.pipeStraight, 2, 8),
            SolutionPlace(.pipeStraight, 2, 9),
            SolutionPlace(.pipeCorner, 2, 10, facing: .west),
            SolutionPlace(.pipeCorner, 1, 10, facing: .east),
            SolutionPlace(.pipeCorner, 4, 6, facing: .south),
            SolutionPlace(.pipeStraight, 4, 7),
            SolutionPlace(.pipeStraight, 4, 8),
            SolutionPlace(.pipeStraight, 4, 9),
            SolutionPlace(.pipeCorner, 4, 10, facing: .north),
            SolutionPlace(.pipeStraight, 5, 10, facing: .east),
            SolutionPlace(.pipeCorner, 6, 10, facing: .south)
        ],
        solutionChains: []
    )

    private static func splitFixtures() -> [FixtureSpec] {
        [
            FixtureSpec(kind: .hopper, origin: GridPoint(3, 0)),
            FixtureSpec(kind: .bin, origin: GridPoint(1, 11)),
            FixtureSpec(kind: .bin, origin: GridPoint(6, 11)),
            FixtureSpec(kind: .wall, origin: GridPoint(3, 6)),
            FixtureSpec(kind: .wall, origin: GridPoint(0, 11)),
            FixtureSpec(kind: .wall, origin: GridPoint(2, 11)),
            FixtureSpec(kind: .wall, origin: GridPoint(5, 11)),
            FixtureSpec(kind: .wall, origin: GridPoint(7, 11))
        ]
    }

    private static func splitLevel(
        id: Int,
        name: String,
        blurb: String,
        split: SplitRatio,
        left: (Double, Double, String),
        right: (Double, Double, String)
    ) -> LevelDefinition {
        LevelDefinition(
            id: id,
            name: name,
            blurb: blurb,
            fixtures: splitFixtures(),
            tray: [
                TrayItem(.splitter, 1),
                TrayItem(.splitterWide, 1),
                TrayItem(.pipeStraight, 20),
                TrayItem(.pipeCorner, 8),
                TrayItem(.chute, 4)
            ],
            hoppers: [HopperConfig(fixtureIndex: 0, rate: 3.6, mix: [.silver: 1])],
            binTargets: [
                BinTargetSpec(binIndex: 0, title: left.2, metric: .flowShare(min: left.0, max: left.1)),
                BinTargetSpec(binIndex: 1, title: right.2, metric: .flowShare(min: right.0, max: right.1))
            ],
            tutorialHint: id == 5
                ? "Tap the splitter until the ratio reads 70/30, then RUN."
                : "Drop a splitter in the falling stream so both bins fill evenly.",
            hintOrigins: [GridPoint(3, 3)],
            solutionPlaces: splitPath(kind: .splitter, split: split, facing: .south)
        )
    }

    private static func splitPath(kind: PartKind, split: SplitRatio, facing: Facing) -> [SolutionPlace] {
        [
            SolutionPlace(.pipeStraight, 3, 1),
            SolutionPlace(.pipeStraight, 3, 2),
            SolutionPlace(kind, 3, 3, facing: facing, split: split),
            SolutionPlace(.pipeCorner, 2, 3, facing: .east),
            SolutionPlace(.pipeStraight, 2, 4),
            SolutionPlace(.pipeStraight, 2, 5),
            SolutionPlace(.pipeStraight, 2, 6),
            SolutionPlace(.pipeStraight, 2, 7),
            SolutionPlace(.pipeStraight, 2, 8),
            SolutionPlace(.pipeStraight, 2, 9),
            SolutionPlace(.pipeCorner, 2, 10, facing: .west),
            SolutionPlace(.pipeCorner, 1, 10, facing: .east),
            SolutionPlace(.pipeCorner, 4, 3, facing: .south),
            SolutionPlace(.pipeStraight, 4, 4),
            SolutionPlace(.pipeStraight, 4, 5),
            SolutionPlace(.pipeStraight, 4, 7),
            SolutionPlace(.pipeStraight, 4, 8),
            SolutionPlace(.pipeStraight, 4, 9),
            SolutionPlace(.pipeCorner, 4, 10, facing: .north),
            SolutionPlace(.pipeStraight, 5, 10, facing: .east),
            SolutionPlace(.pipeCorner, 6, 10, facing: .south)
        ]
    }
}
