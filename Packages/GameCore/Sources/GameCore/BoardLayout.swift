import Foundation

/// Shared board geometry so SwiftUI (Y-down) and SpriteKit (Y-up) agree on cells.
public struct BoardLayout: Equatable, Sendable {
    public var viewWidth: Double
    public var viewHeight: Double
    public var cell: Double
    public var originX: Double
    /// SpriteKit Y of the board's bottom edge.
    public var originY: Double

    public init(viewWidth: Double, viewHeight: Double, cell: Double, originX: Double, originY: Double) {
        self.viewWidth = viewWidth
        self.viewHeight = viewHeight
        self.cell = cell
        self.originX = originX
        self.originY = originY
    }

    public static func fit(
        viewWidth: Double,
        viewHeight: Double,
        topReserve: Double = 196,
        bottomReserve: Double = 248
    ) -> BoardLayout {
        let availableHeight = max(120, viewHeight - topReserve - bottomReserve)
        let availableWidth = max(120, viewWidth - 24)
        let cell = floor(min(availableWidth / Double(Grid.columns), availableHeight / Double(Grid.rows)))
        let boardWidth = cell * Double(Grid.columns)
        let boardHeight = cell * Double(Grid.rows)
        return BoardLayout(
            viewWidth: viewWidth,
            viewHeight: viewHeight,
            cell: cell,
            originX: (viewWidth - boardWidth) / 2,
            originY: bottomReserve + (availableHeight - boardHeight) / 2
        )
    }

    /// Convert a SwiftUI / UIKit point (origin top-left, Y down) into SpriteKit scene space (Y up).
    public func scenePoint(viewX: Double, viewY: Double) -> (x: Double, y: Double) {
        (viewX, viewHeight - viewY)
    }

    public func cell(atViewX x: Double, y: Double) -> GridPoint? {
        let scene = scenePoint(viewX: x, viewY: y)
        return cell(atSceneX: scene.x, y: scene.y)
    }

    public func cell(atSceneX x: Double, y: Double) -> GridPoint? {
        guard cell > 0 else { return nil }
        let localX = x - originX
        let localY = y - originY
        let col = Int(floor(localX / cell))
        let rowFromBottom = Int(floor(localY / cell))
        let row = Grid.rows - 1 - rowFromBottom
        let grid = GridPoint(col, row)
        return Grid.contains(grid) ? grid : nil
    }

    public func center(of point: GridPoint) -> (x: Double, y: Double) {
        (
            originX + (Double(point.x) + 0.5) * cell,
            originY + (Double(Grid.rows - 1 - point.y) + 0.5) * cell
        )
    }

    public func center(of part: PlacedPart) -> (x: Double, y: Double) {
        let size = part.kind.size
        return (
            originX + (Double(part.origin.x) + Double(size.width) / 2) * cell,
            originY + (Double(Grid.rows) - Double(part.origin.y) - Double(size.height) / 2) * cell
        )
    }

    public func scenePoint(gridX: Double, gridY: Double) -> (x: Double, y: Double) {
        (
            originX + gridX * cell,
            originY + (Double(Grid.rows) - gridY) * cell
        )
    }
}
