import Foundation

public struct Marble: Equatable, Identifiable, Sendable {
    public let id: Int
    public var x: Double
    public var y: Double
    public var vx: Double
    public var vy: Double
    public var color: MarbleColor
    public var guided: Bool
    public var splitOwner: Int
    public var splitLeft: Bool
    public var cornerID: Int
    public var cornerExit: Facing

    public init(
        id: Int,
        x: Double,
        y: Double,
        vx: Double,
        vy: Double,
        color: MarbleColor,
        guided: Bool = false,
        splitOwner: Int = 0,
        splitLeft: Bool = false,
        cornerID: Int = 0,
        cornerExit: Facing = .south
    ) {
        self.id = id
        self.x = x
        self.y = y
        self.vx = vx
        self.vy = vy
        self.color = color
        self.guided = guided
        self.splitOwner = splitOwner
        self.splitLeft = splitLeft
        self.cornerID = cornerID
        self.cornerExit = cornerExit
    }
}

public struct HopperConfig: Equatable, Sendable {
    public var fixtureIndex: Int
    public var rate: Double
    public var mix: [MarbleColor: Double]

    public init(fixtureIndex: Int, rate: Double, mix: [MarbleColor: Double]) {
        self.fixtureIndex = fixtureIndex
        self.rate = max(0.2, rate)
        self.mix = mix
    }
}

public struct MarbleSim: Equatable, Sendable {
    public static let maxMarbles = 80
    public static let gravity = 16.0
    public static let radius = 0.15

    public private(set) var marbles: [Marble]
    public private(set) var delivered: [Delivery]
    public private(set) var lost: Int
    public var elapsed: Double

    private var nextID: Int
    private var spawnAccumulators: [Int: Double]
    private var splitCounters: [Int: Int]
    private var generator: SeededGenerator
    private var hoppers: [HopperRuntime]
    private var bins: [BinRuntime]

    public init(level: LevelDefinition, board: Board, seed: UInt64 = 1) {
        self.marbles = []
        self.delivered = []
        self.lost = 0
        self.elapsed = 0
        self.nextID = 1
        self.spawnAccumulators = [:]
        self.splitCounters = [:]
        self.generator = SeededGenerator(seed: seed)
        self.hoppers = []
        self.bins = []
        bind(level: level, board: board)
    }

    public mutating func reset(level: LevelDefinition, board: Board, seed: UInt64) {
        self = MarbleSim(level: level, board: board, seed: seed)
    }

    public mutating func bind(level: LevelDefinition, board: Board) {
        let hoppersOnBoard = board.parts.filter { $0.kind == .hopper }
        hoppers = level.hoppers.compactMap { config in
            guard config.fixtureIndex >= 0, config.fixtureIndex < hoppersOnBoard.count else { return nil }
            return HopperRuntime(part: hoppersOnBoard[config.fixtureIndex], config: config)
        }
        let binsOnBoard = board.parts.filter { $0.kind == .bin }
        bins = binsOnBoard.enumerated().map { index, part in
            BinRuntime(part: part, index: index)
        }
        for hopper in hoppers {
            spawnAccumulators[hopper.part.id] = 0
        }
    }

    public mutating func tick(deltaTime: Double, board: Board, power: PowerState) {
        let dt = deltaTime.isFinite && deltaTime > 0 ? min(deltaTime, 1.0 / 20.0) : 0
        guard dt > 0 else { return }
        elapsed += dt
        spawn(dt: dt)
        var kept: [Marble] = []
        kept.reserveCapacity(marbles.count)
        for var marble in marbles {
            step(&marble, dt: dt, board: board, power: power)
            if let bin = capturingBin(for: marble) {
                delivered.append(Delivery(time: elapsed, binID: bin.part.id, color: marble.color))
                continue
            }
            if marble.y > Double(Grid.rows) + 0.6 || marble.x < -0.6 || marble.x > Double(Grid.columns) + 0.6 {
                lost += 1
                continue
            }
            kept.append(marble)
        }
        marbles = kept
    }

    public func binID(at index: Int, board: Board) -> Int? {
        let binsOnBoard = board.parts.filter { $0.kind == .bin }
        guard index >= 0, index < binsOnBoard.count else { return nil }
        return binsOnBoard[index].id
    }

    private mutating func spawn(dt: Double) {
        for hopper in hoppers {
            spawnAccumulators[hopper.part.id, default: 0] += dt
            let interval = 1.0 / hopper.config.rate
            var spawned = 0
            while spawnAccumulators[hopper.part.id, default: 0] >= interval && spawned < 3 {
                spawnAccumulators[hopper.part.id, default: 0] -= interval
                if marbles.count >= Self.maxMarbles { break }
                let color = pickColor(hopper.config.mix)
                let jitter = (generator.nextUnitInterval() - 0.5) * 0.12
                let marble = Marble(
                    id: nextID,
                    x: Double(hopper.part.origin.x) + 0.5 + jitter,
                    y: Double(hopper.part.origin.y) + 1.08,
                    vx: jitter * 0.4,
                    vy: 1.2,
                    color: color
                )
                nextID += 1
                marbles.append(marble)
                spawned += 1
            }
        }
    }

    private mutating func pickColor(_ mix: [MarbleColor: Double]) -> MarbleColor {
        let silver = max(0, mix[.silver] ?? 0)
        let red = max(0, mix[.red] ?? 0)
        let blue = max(0, mix[.blue] ?? 0)
        let total = silver + red + blue
        if total <= 0 { return .silver }
        let roll = generator.nextUnitInterval() * total
        if roll < silver { return .silver }
        if roll < silver + red { return .red }
        return .blue
    }

    private mutating func step(_ marble: inout Marble, dt: Double, board: Board, power: PowerState) {
        if let guide = guidePart(for: marble, board: board) {
            applyGuide(&marble, part: guide, dt: dt, board: board, power: power)
            marble.guided = true
            return
        }

        marble.guided = false
        marble.vy += Self.gravity * dt
        marble.vy = min(marble.vy, 9.5)
        marble.vx *= 0.992
        marble.x += marble.vx * dt
        marble.y += marble.vy * dt
        resolveSolids(&marble, board: board)
        funnelTowardGuides(&marble, board: board)
    }

    private func guidePart(for marble: Marble, board: Board) -> PlacedPart? {
        let cell = GridPoint(Int(floor(marble.x)), Int(floor(marble.y)))
        if let part = board.part(at: cell), part.kind.isGuide || part.kind == .bin {
            return part
        }
        // Generous mouth: a marble just above a guide is pulled in.
        let below = GridPoint(cell.x, cell.y + 1)
        if marble.y - Double(cell.y) > 0.72, let part = board.part(at: below), part.kind.isGuide {
            let cx = Double(below.x) + 0.5
            if abs(marble.x - cx) < 0.62 {
                return part
            }
        }
        return nil
    }

    private mutating func applyGuide(_ marble: inout Marble, part: PlacedPart, dt: Double, board: Board, power: PowerState) {
        switch part.kind {
        case .pipeStraight:
            followPipe(&marble, part: part, dt: dt)
        case .pipeCorner:
            followCorner(&marble, part: part, dt: dt)
        case .chute:
            followChute(&marble, part: part, dt: dt)
        case .splitter, .splitterWide:
            followSplitter(&marble, part: part, dt: dt)
        case .colorSorter:
            followSorter(&marble, part: part, dt: dt)
        case .conveyor2, .conveyor3:
            followConveyor(&marble, part: part, dt: dt, power: power)
        case .bin:
            let cx = Double(part.origin.x) + 0.5
            marble.x += (cx - marble.x) * min(1, 10 * dt)
            marble.y += 3.2 * dt
            marble.vx = 0
            marble.vy = 3.2
        default:
            marble.vy += Self.gravity * dt
            marble.y += marble.vy * dt
        }
        _ = board
    }

    private func followPipe(_ marble: inout Marble, part: PlacedPart, dt: Double) {
        let cx = Double(part.origin.x) + 0.5
        let cy = Double(part.origin.y) + 0.5
        let horizontal = part.facing == .east || part.facing == .west
        if horizontal {
            marble.y = cy
            let dir = part.facing == .west ? -1.0 : 1.0
            marble.vx = dir * 4.2
            marble.vy = 0
            marble.x += marble.vx * dt
        } else {
            marble.x = cx
            marble.vx = 0
            marble.vy = 4.6
            marble.y += marble.vy * dt
        }
    }

    private func followCorner(_ marble: inout Marble, part: PlacedPart, dt: Double) {
        let openings = cornerOpenings(part.facing)
        let cx = Double(part.origin.x) + 0.5
        let cy = Double(part.origin.y) + 0.5
        if marble.cornerID != part.id {
            marble.cornerExit = lockedCornerExit(marble: marble, openings: openings)
            marble.cornerID = part.id
        }
        let exit = marble.cornerExit
        let speed = 4.6
        // Ride the elbow: close the inbound axis first, then leave through the locked exit.
        if exit == .south || exit == .north {
            marble.x += (cx - marble.x) * min(1, 16 * dt)
        } else {
            marble.y += (cy - marble.y) * min(1, 16 * dt)
        }
        marble.vx = Double(exit.dx) * speed
        marble.vy = Double(exit.dy) * speed
        marble.x += marble.vx * dt
        marble.y += marble.vy * dt
    }

    private func lockedCornerExit(marble: Marble, openings: [Facing]) -> Facing {
        let incoming: Facing
        if abs(marble.vx) > abs(marble.vy) + 0.05 {
            incoming = marble.vx > 0 ? .west : .east
        } else {
            incoming = marble.vy >= 0 ? .north : .south
        }
        if openings.contains(incoming), let other = openings.first(where: { $0 != incoming }) {
            return other
        }
        // Prefer a downward or sideways exit when the inbound face is ambiguous.
        if openings.contains(.south) { return .south }
        if openings.contains(.east) { return .east }
        if openings.contains(.west) { return .west }
        return openings[0]
    }

    private func followChute(_ marble: inout Marble, part: PlacedPart, dt: Double) {
        let cx = Double(part.origin.x) + 0.5
        let cy = Double(part.origin.y) + 0.5
        let dir = Double(part.facing == .west ? -1 : (part.facing == .east ? 1 : (part.facing == .north ? 0 : 0)))
        if part.facing == .east || part.facing == .west {
            marble.vx = dir * 4.2
            marble.vy = 2.6
            marble.x += marble.vx * dt
            marble.y += marble.vy * dt
            marble.y = min(marble.y, cy + 0.42)
        } else {
            marble.x = cx
            marble.vy = 4.2
            marble.y += marble.vy * dt
        }
    }

    private mutating func followSplitter(_ marble: inout Marble, part: PlacedPart, dt: Double) {
        let size = part.kind.size
        let cx = Double(part.origin.x) + Double(size.width) / 2.0
        let cy = Double(part.origin.y) + 0.5
        marble.x += (cx - marble.x) * min(1, 10 * dt)
        marble.y += (cy - marble.y) * min(1, 8 * dt)

        if marble.splitOwner != part.id {
            let counter = splitCounters[part.id, default: 0]
            marble.splitLeft = part.split.sendsLeft(counter: counter)
            marble.splitOwner = part.id
            splitCounters[part.id] = counter + 1
        }
        let dir = marble.splitLeft ? -1.0 : 1.0
        marble.vx = dir * 4.6
        marble.vy = 0.6
        marble.x += marble.vx * dt
        marble.y = cy + 0.15
        let leftEdge = Double(part.origin.x) - 0.08
        let rightEdge = Double(part.origin.x + size.width) + 0.08
        if marble.splitLeft && marble.x < Double(part.origin.x) + 0.22 {
            marble.x = leftEdge
        } else if !marble.splitLeft && marble.x > Double(part.origin.x + size.width) - 0.22 {
            marble.x = rightEdge
        }
    }

    private func followSorter(_ marble: inout Marble, part: PlacedPart, dt: Double) {
        let cx = Double(part.origin.x) + 0.5
        let cy = Double(part.origin.y) + 0.5
        marble.x += (cx - marble.x) * min(1, 10 * dt)
        marble.y += (cy - marble.y) * min(1, 8 * dt)

        let redGoesEast = part.facing != .west
        let goEast: Bool
        switch marble.color {
        case .red: goEast = redGoesEast
        case .blue: goEast = !redGoesEast
        case .silver: goEast = redGoesEast
        }
        let dir = goEast ? 1.0 : -1.0
        marble.vx = dir * 4.6
        marble.vy = 0.6
        marble.x += marble.vx * dt
        marble.y = cy + 0.15
        if goEast && marble.x > Double(part.origin.x) + 0.78 {
            marble.x = Double(part.origin.x) + 1.08
        } else if !goEast && marble.x < Double(part.origin.x) + 0.22 {
            marble.x = Double(part.origin.x) - 0.08
        }
    }

    private func followConveyor(_ marble: inout Marble, part: PlacedPart, dt: Double, power: PowerState) {
        let drive = power.conveyor(for: part.id)
        let beltY = Double(part.origin.y) + 0.42
        if let drive, drive.powered, !drive.jammed {
            let speed = 3.4 * max(0.35, drive.rpm / 60.0)
            marble.vx = Double(drive.direction) * speed
            marble.x += marble.vx * dt
        } else {
            marble.vx *= 0.8
            marble.x += marble.vx * dt
        }
        let left = Double(part.origin.x) + 0.5
        let right = Double(part.origin.x + part.kind.size.width) - 0.5
        let leavingLeft = (drive?.direction ?? 0) < 0 && marble.x <= left
        let leavingRight = (drive?.direction ?? 0) > 0 && marble.x >= right
        if leavingLeft || leavingRight || marble.x < Double(part.origin.x) || marble.x > Double(part.origin.x + part.kind.size.width) {
            marble.y = Double(part.origin.y) + 1.08
            marble.vy = 3.6
            return
        }
        marble.y += (beltY - marble.y) * min(1, 12 * dt)
        marble.vy = 0
    }

    private func resolveSolids(_ marble: inout Marble, board: Board) {
        let minX = marble.x - Self.radius
        let maxX = marble.x + Self.radius
        let minY = marble.y - Self.radius
        let maxY = marble.y + Self.radius
        let x0 = Int(floor(minX))
        let x1 = Int(floor(maxX))
        let y0 = Int(floor(minY))
        let y1 = Int(floor(maxY))
        for y in y0...y1 {
            for x in x0...x1 {
                let point = GridPoint(x, y)
                guard let part = board.part(at: point), part.kind.isSolid else { continue }
                let left = Double(x)
                let right = Double(x + 1)
                let top = Double(y)
                let bottom = Double(y + 1)
                let overlapL = maxX - left
                let overlapR = right - minX
                let overlapT = maxY - top
                let overlapB = bottom - minY
                let minOverlap = min(overlapL, overlapR, overlapT, overlapB)
                if minOverlap == overlapT {
                    marble.y = top - Self.radius
                    marble.vy = min(0, marble.vy)
                } else if minOverlap == overlapB {
                    marble.y = bottom + Self.radius
                    marble.vy = max(0, marble.vy)
                } else if minOverlap == overlapL {
                    marble.x = left - Self.radius
                    marble.vx = min(0, marble.vx) * 0.2
                } else {
                    marble.x = right + Self.radius
                    marble.vx = max(0, marble.vx) * 0.2
                }
            }
        }
        if marble.x < Self.radius {
            marble.x = Self.radius
            marble.vx = abs(marble.vx) * 0.2
        }
        if marble.x > Double(Grid.columns) - Self.radius {
            marble.x = Double(Grid.columns) - Self.radius
            marble.vx = -abs(marble.vx) * 0.2
        }
    }

    private func funnelTowardGuides(_ marble: inout Marble, board: Board) {
        let cell = GridPoint(Int(floor(marble.x)), Int(floor(marble.y)))
        let candidates = [
            cell,
            cell.offset(0, 1),
            cell.offset(-1, 1),
            cell.offset(1, 1),
            cell.offset(-1, 0),
            cell.offset(1, 0)
        ]
        for point in candidates {
            guard let part = board.part(at: point), part.kind.isGuide else { continue }
            let cx = Double(point.x) + 0.5
            if abs(marble.x - cx) < 0.7 && marble.y <= Double(point.y) + 0.2 {
                marble.x += (cx - marble.x) * 0.18
                break
            }
        }
    }

    private func capturingBin(for marble: Marble) -> BinRuntime? {
        for bin in bins {
            let cx = Double(bin.part.origin.x) + 0.5
            let cy = Double(bin.part.origin.y) + 0.5
            if abs(marble.x - cx) <= 0.62 && abs(marble.y - cy) <= 0.62 {
                return bin
            }
        }
        return nil
    }

    private func cornerOpenings(_ facing: Facing) -> [Facing] {
        switch facing {
        case .north: return [.north, .east]
        case .east: return [.east, .south]
        case .south: return [.south, .west]
        case .west: return [.west, .north]
        }
    }

    private func nearestOpening(marble: Marble, openings: [Facing], center: (Double, Double)) -> Facing {
        var best = openings[0]
        var bestScore = Double.greatestFiniteMagnitude
        for opening in openings {
            let ox = center.0 + Double(opening.dx) * 0.5
            let oy = center.1 + Double(opening.dy) * 0.5
            let score = hypot(marble.x - ox, marble.y - oy)
            if score < bestScore {
                bestScore = score
                best = opening
            }
        }
        return best
    }
}

private struct HopperRuntime: Equatable, Sendable {
    var part: PlacedPart
    var config: HopperConfig
}

private struct BinRuntime: Equatable, Sendable {
    var part: PlacedPart
    var index: Int
}
