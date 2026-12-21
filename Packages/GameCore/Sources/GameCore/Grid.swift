import Foundation

public struct GridPoint: Hashable, Equatable, Sendable, Codable {
    public var x: Int
    public var y: Int

    public init(_ x: Int, _ y: Int) {
        self.x = x
        self.y = y
    }

    public func offset(_ dx: Int, _ dy: Int) -> GridPoint {
        GridPoint(x + dx, y + dy)
    }

    public static let cardinal: [(Int, Int)] = [(0, -1), (1, 0), (0, 1), (-1, 0)]
}

public enum Facing: Int, CaseIterable, Equatable, Sendable, Codable {
    case north = 0
    case east = 1
    case south = 2
    case west = 3

    public var dx: Int {
        switch self {
        case .north: return 0
        case .east: return 1
        case .south: return 0
        case .west: return -1
        }
    }

    public var dy: Int {
        switch self {
        case .north: return -1
        case .east: return 0
        case .south: return 1
        case .west: return 0
        }
    }

    public var opposite: Facing {
        Facing(rawValue: (rawValue + 2) % 4) ?? .north
    }

    public var clockwise: Facing {
        Facing(rawValue: (rawValue + 1) % 4) ?? .north
    }

    public mutating func rotateClockwise() {
        self = clockwise
    }
}

public enum Grid {
    public static let columns = 8
    public static let rows = 12

    public static func contains(_ point: GridPoint) -> Bool {
        point.x >= 0 && point.x < columns && point.y >= 0 && point.y < rows
    }

    public static func contains(x: Int, y: Int) -> Bool {
        contains(GridPoint(x, y))
    }
}
