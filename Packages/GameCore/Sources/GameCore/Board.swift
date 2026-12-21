import Foundation

public enum PlaceError: Error, Equatable, Sendable {
    case outOfBounds
    case occupied
    case unknownPart
    case fixtureLocked
    case trayEmpty
    case invalidChain
    case notRunningAllowed
}

public struct Board: Equatable, Sendable {
    public private(set) var parts: [PlacedPart]
    public private(set) var chains: [ChainLink]
    public private(set) var tray: [PartKind: Int]
    private var nextID: Int

    public init(fixtures: [FixtureSpec] = [], tray: [TrayItem] = []) {
        self.parts = []
        self.chains = []
        self.tray = [:]
        self.nextID = 1
        for item in tray {
            self.tray[item.kind, default: 0] += max(0, item.count)
        }
        for fixture in fixtures {
            _ = placeUnchecked(
                kind: fixture.kind,
                origin: fixture.origin,
                facing: fixture.facing,
                split: fixture.split,
                isFixture: true
            )
        }
    }

    public var occupancy: [GridPoint: Int] {
        var map: [GridPoint: Int] = [:]
        for part in parts {
            for cell in part.occupiedCells {
                map[cell] = part.id
            }
        }
        return map
    }

    public func part(id: Int) -> PlacedPart? {
        parts.first { $0.id == id }
    }

    public func part(at point: GridPoint) -> PlacedPart? {
        guard let id = occupancy[point] else { return nil }
        return part(id: id)
    }

    public func remaining(_ kind: PartKind) -> Int {
        tray[kind, default: 0]
    }

    public func cellsFit(_ kind: PartKind, origin: GridPoint) -> Bool {
        let size = kind.size
        guard size.width > 0, size.height > 0 else { return false }
        for dy in 0..<size.height {
            for dx in 0..<size.width {
                if !Grid.contains(x: origin.x + dx, y: origin.y + dy) {
                    return false
                }
            }
        }
        return true
    }

    public func canPlace(_ kind: PartKind, origin: GridPoint) -> Bool {
        canPlace(kind, origin: origin, ignoring: nil)
    }

    public func canPlace(_ kind: PartKind, origin: GridPoint, ignoring ignoredID: Int?) -> Bool {
        guard kind != .chain, !kind.isFixture else { return false }
        guard cellsFit(kind, origin: origin) else { return false }
        let taken = occupancy
        let size = kind.size
        for dy in 0..<size.height {
            for dx in 0..<size.width {
                if let occupant = taken[GridPoint(origin.x + dx, origin.y + dy)], occupant != ignoredID {
                    return false
                }
            }
        }
        return true
    }

    public func canMove(id: Int, to origin: GridPoint) -> Bool {
        guard let part = part(id: id), !part.isFixture, part.kind != .chain else { return false }
        return canPlace(part.kind, origin: origin, ignoring: id)
    }

    public func placementPreview(_ kind: PartKind, origin: GridPoint, ignoring ignoredID: Int? = nil) -> PlacementPreview {
        let inBounds = cellsFit(kind, origin: origin)
        let remainingOK = ignoredID != nil || remaining(kind) > 0
        let valid = canPlace(kind, origin: origin, ignoring: ignoredID) && remainingOK
        var cells: [GridPoint] = []
        if kind != .chain {
            let size = kind.size
            for dy in 0..<max(size.height, 1) {
                for dx in 0..<max(size.width, 1) {
                    cells.append(origin.offset(dx, dy))
                }
            }
        }
        return PlacementPreview(kind: kind, origin: origin, cells: cells, isValid: valid, inBounds: inBounds)
    }

    @discardableResult
    public mutating func place(_ kind: PartKind, origin: GridPoint, facing: Facing = .south, split: SplitRatio = .even) -> Result<PlacedPart, PlaceError> {
        guard kind != .chain else { return .failure(.unknownPart) }
        guard !kind.isFixture else { return .failure(.fixtureLocked) }
        guard remaining(kind) > 0 else { return .failure(.trayEmpty) }
        guard cellsFit(kind, origin: origin) else { return .failure(.outOfBounds) }
        guard canPlace(kind, origin: origin) else { return .failure(.occupied) }
        let placed = placeUnchecked(kind: kind, origin: origin, facing: facing, split: split, isFixture: false)
        tray[kind, default: 0] -= 1
        return .success(placed)
    }

    @discardableResult
    public mutating func rotate(id: Int) -> Bool {
        guard let index = parts.firstIndex(where: { $0.id == id }) else { return false }
        guard !parts[index].isFixture else { return false }
        if parts[index].kind == .splitter || parts[index].kind == .splitterWide {
            parts[index].split.cycle()
            return true
        }
        if parts[index].kind == .colorSorter {
            parts[index].facing = parts[index].facing == .east ? .west : .east
            return true
        }
        guard parts[index].kind.canRotate else { return false }
        if parts[index].kind == .pipeStraight {
            let horizontal = parts[index].facing == .east || parts[index].facing == .west
            parts[index].facing = horizontal ? .south : .east
            return true
        }
        parts[index].facing.rotateClockwise()
        return true
    }

    @discardableResult
    public mutating func move(id: Int, to origin: GridPoint) -> Bool {
        guard canMove(id: id, to: origin) else { return false }
        guard let index = parts.firstIndex(where: { $0.id == id }) else { return false }
        parts[index].origin = origin
        dropInvalidChains()
        return true
    }

    @discardableResult
    public mutating func remove(id: Int) -> Bool {
        guard let index = parts.firstIndex(where: { $0.id == id }) else { return false }
        guard !parts[index].isFixture else { return false }
        let kind = parts[index].kind
        parts.remove(at: index)
        tray[kind, default: 0] += 1
        let detached = chains.filter { $0.cogA == id || $0.cogB == id }
        chains.removeAll { $0.cogA == id || $0.cogB == id }
        tray[.chain, default: 0] += detached.count
        return true
    }

    public func canChain(_ a: Int, _ b: Int) -> Bool {
        guard a != b, let left = part(id: a), let right = part(id: b) else { return false }
        guard left.kind.isBeltLinkable, right.kind.isBeltLinkable else { return false }
        guard left.kind.isCogLike || right.kind.isCogLike else { return false }
        if chains.contains(ChainLink(a, b)) { return false }
        let dx = left.center.x - right.center.x
        let dy = left.center.y - right.center.y
        let distance = (dx * dx + dy * dy).squareRoot()
        return distance >= 1.4 && distance <= 6.2
    }

    public func beltLinkableParts() -> [PlacedPart] {
        parts.filter { $0.kind.isBeltLinkable }
    }

    public func validChainTargets(from id: Int) -> [PlacedPart] {
        beltLinkableParts().filter { canChain(id, $0.id) }
    }

    @discardableResult
    public mutating func addChain(_ a: Int, _ b: Int) -> Result<ChainLink, PlaceError> {
        guard remaining(.chain) > 0 else { return .failure(.trayEmpty) }
        guard canChain(a, b) else { return .failure(.invalidChain) }
        let link = ChainLink(a, b)
        chains.append(link)
        tray[.chain, default: 0] -= 1
        return .success(link)
    }

    @discardableResult
    public mutating func removeChain(_ link: ChainLink) -> Bool {
        guard let index = chains.firstIndex(of: link) else { return false }
        chains.remove(at: index)
        tray[.chain, default: 0] += 1
        return true
    }

    public func cogLikeParts() -> [PlacedPart] {
        parts.filter { $0.kind.isCogLike }
    }

    public func meshingPairs() -> [(PlacedPart, PlacedPart)] {
        let cogs = cogLikeParts()
        var pairs: [(PlacedPart, PlacedPart)] = []
        for i in 0..<cogs.count {
            for j in (i + 1)..<cogs.count {
                if meshes(cogs[i], cogs[j]) {
                    pairs.append((cogs[i], cogs[j]))
                }
            }
        }
        return pairs
    }

    public func meshes(_ a: PlacedPart, _ b: PlacedPart) -> Bool {
        guard a.kind.isCogLike, b.kind.isCogLike, a.id != b.id else { return false }
        let cellsB = Set(b.occupiedCells)
        for cell in a.occupiedCells {
            for (dx, dy) in GridPoint.cardinal {
                if cellsB.contains(cell.offset(dx, dy)) {
                    return true
                }
            }
        }
        return false
    }

    public func conveyorTouchesCog(_ conveyor: PlacedPart, _ cog: PlacedPart) -> Bool {
        guard conveyor.kind.isConveyor, cog.kind.isCogLike else { return false }
        let cogCells = Set(cog.occupiedCells)
        for cell in conveyor.occupiedCells {
            for (dx, dy) in GridPoint.cardinal {
                if cogCells.contains(cell.offset(dx, dy)) {
                    return true
                }
            }
        }
        return false
    }

    private mutating func dropInvalidChains() {
        let kept = chains.filter { canChainIgnoringExisting($0.cogA, $0.cogB) }
        let removed = chains.count - kept.count
        if removed > 0 {
            tray[.chain, default: 0] += removed
            chains = kept
        }
    }

    private func canChainIgnoringExisting(_ a: Int, _ b: Int) -> Bool {
        guard a != b, let left = part(id: a), let right = part(id: b) else { return false }
        guard left.kind.isBeltLinkable, right.kind.isBeltLinkable else { return false }
        guard left.kind.isCogLike || right.kind.isCogLike else { return false }
        let dx = left.center.x - right.center.x
        let dy = left.center.y - right.center.y
        let distance = (dx * dx + dy * dy).squareRoot()
        return distance >= 1.4 && distance <= 6.2
    }

    @discardableResult
    private mutating func placeUnchecked(
        kind: PartKind,
        origin: GridPoint,
        facing: Facing,
        split: SplitRatio,
        isFixture: Bool
    ) -> PlacedPart {
        let placed = PlacedPart(
            id: nextID,
            kind: kind,
            origin: origin,
            facing: facing,
            split: split,
            isFixture: isFixture
        )
        nextID += 1
        parts.append(placed)
        return placed
    }
}

public struct PlacementPreview: Equatable, Sendable {
    public var kind: PartKind
    public var origin: GridPoint
    public var cells: [GridPoint]
    public var isValid: Bool
    public var inBounds: Bool

    public init(kind: PartKind, origin: GridPoint, cells: [GridPoint], isValid: Bool, inBounds: Bool) {
        self.kind = kind
        self.origin = origin
        self.cells = cells
        self.isValid = isValid
        self.inBounds = inBounds
    }
}
