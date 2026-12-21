import GameCore
import SpriteKit
import UIKit

final class GameScene: SKScene {
    private let model: GameModel
    private let boardNode = SKNode()
    private let marbleNode = SKNode()
    private let previewNode = SKSpriteNode()
    private var partNodes: [Int: SKSpriteNode] = [:]
    private var marbleNodes: [Int: SKSpriteNode] = [:]
    private var chainNodes: [SKSpriteNode] = []
    private var lastTime: TimeInterval?
    private var beltFrame = 0
    private var beltTimer: Double = 0
    private var cell: CGFloat = 28
    private var origin: CGPoint = .zero

    init(model: GameModel, size: CGSize) {
        self.model = model
        super.init(size: size)
        scaleMode = .resizeFill
        anchorPoint = .zero
        backgroundColor = GamePalette.ink
    }

    required init?(coder aDecoder: NSCoder) {
        nil
    }

    override func didMove(to view: SKView) {
        view.preferredFramesPerSecond = 60
        view.ignoresSiblingOrder = true
        view.isMultipleTouchEnabled = false
        if boardNode.parent == nil {
            addChild(boardNode)
            marbleNode.zPosition = 20
            addChild(marbleNode)
            previewNode.zPosition = 30
            previewNode.alpha = 0.7
            addChild(previewNode)
        }
        layoutBoard()
        rebuildBoard()
    }

    override func didChangeSize(_ oldSize: CGSize) {
        layoutBoard()
        rebuildBoard()
    }

    override func update(_ currentTime: TimeInterval) {
        let raw: Double
        if let lastTime {
            raw = currentTime - lastTime
        } else {
            raw = 0
        }
        lastTime = currentTime
        model.tick(deltaTime: raw)
        beltTimer += raw
        if beltTimer > 0.12 {
            beltTimer = 0
            beltFrame = (beltFrame + 1) % 4
        }
        syncParts()
        syncMarbles()
        syncPreview()
    }

    func cell(atViewPoint point: CGPoint) -> GridPoint? {
        let localX = point.x - origin.x
        let localY = point.y - origin.y
        let col = Int(floor(localX / cell))
        let rowFromBottom = Int(floor(localY / cell))
        let row = Grid.rows - 1 - rowFromBottom
        let grid = GridPoint(col, row)
        return Grid.contains(grid) ? grid : nil
    }

    private func layoutBoard() {
        let topReserve: CGFloat = 168
        let bottomReserve: CGFloat = 210
        let availableHeight = max(120, size.height - topReserve - bottomReserve)
        let availableWidth = max(120, size.width - 24)
        cell = floor(min(availableWidth / CGFloat(Grid.columns), availableHeight / CGFloat(Grid.rows)))
        let boardWidth = cell * CGFloat(Grid.columns)
        let boardHeight = cell * CGFloat(Grid.rows)
        origin = CGPoint(
            x: (size.width - boardWidth) / 2,
            y: bottomReserve + (availableHeight - boardHeight) / 2
        )
        boardNode.position = origin
    }

    private func rebuildBoard() {
        boardNode.removeAllChildren()
        partNodes.removeAll()
        chainNodes.removeAll()
        for row in 0..<Grid.rows {
            for col in 0..<Grid.columns {
                let tile = SKSpriteNode(texture: PixelArt.tile(), size: CGSize(width: cell, height: cell))
                tile.position = center(of: GridPoint(col, row))
                tile.zPosition = 0
                boardNode.addChild(tile)
            }
        }
        syncParts(force: true)
    }

    private func syncParts(force: Bool = false) {
        let live = Set(model.board.parts.map(\.id))
        for id in partNodes.keys where !live.contains(id) {
            partNodes[id]?.removeFromParent()
            partNodes[id] = nil
        }
        for part in model.board.parts {
            let node = partNodes[part.id] ?? makePartNode(part)
            configure(node, part: part)
            partNodes[part.id] = node
        }
        for node in chainNodes {
            node.removeFromParent()
        }
        chainNodes.removeAll()
        for link in model.board.chains {
            guard let a = model.board.part(id: link.cogA), let b = model.board.part(id: link.cogB) else { continue }
            let start = center(of: a)
            let end = center(of: b)
            let dx = end.x - start.x
            let dy = end.y - start.y
            let length = hypot(dx, dy)
            let chain = SKSpriteNode(texture: PixelArt.chain(), size: CGSize(width: length, height: cell * 0.28))
            chain.position = CGPoint(x: (start.x + end.x) / 2, y: (start.y + end.y) / 2)
            chain.zRotation = atan2(dy, dx)
            chain.zPosition = 8
            boardNode.addChild(chain)
            chainNodes.append(chain)
        }
        _ = force
    }

    private func makePartNode(_ part: PlacedPart) -> SKSpriteNode {
        let node = SKSpriteNode()
        node.zPosition = 10
        boardNode.addChild(node)
        return node
    }

    private func configure(_ node: SKSpriteNode, part: PlacedPart) {
        let size = part.kind.size
        node.size = CGSize(width: cell * CGFloat(size.width), height: cell * CGFloat(size.height))
        node.position = center(of: part)
        node.texture = texture(for: part)
        node.zRotation = 0
        if part.kind.isCogLike, let spin = model.power.spin(for: part.id), spin.rpm > 0 {
            let turns = CGFloat(model.simulation.session.sim.elapsed * spin.rpm / 60.0)
            node.zRotation = turns * .pi * 2 * CGFloat(spin.direction) * -1
        }
        if model.hud.selectedPartID == part.id {
            node.color = GamePalette.brassLight
            node.colorBlendFactor = 0.25
        } else {
            node.colorBlendFactor = 0
        }
        if part.kind == .motor {
            node.color = model.power.hasJam ? GamePalette.ledRed : (model.mode == .running ? GamePalette.ledGreen : GamePalette.steel)
            node.colorBlendFactor = 0.15
        }
    }

    private func texture(for part: PlacedPart) -> SKTexture {
        switch part.kind {
        case .motor: return PixelArt.motor()
        case .smallCog: return PixelArt.cog(large: false)
        case .largeCog: return PixelArt.cog(large: true)
        case .conveyor2: return PixelArt.conveyor(length: 2, frame: beltFrame)
        case .conveyor3: return PixelArt.conveyor(length: 3, frame: beltFrame)
        case .chute: return PixelArt.chute(part.facing)
        case .pipeStraight:
            return PixelArt.pipe(horizontal: part.facing == .east || part.facing == .west)
        case .pipeCorner: return PixelArt.corner(part.facing)
        case .splitter: return PixelArt.splitter(wide: false, ratio: part.split)
        case .splitterWide: return PixelArt.splitter(wide: true, ratio: part.split)
        case .colorSorter: return PixelArt.sorter(part.facing)
        case .hopper: return PixelArt.hopper()
        case .bin: return PixelArt.bin()
        case .wall: return PixelArt.wall()
        case .chain: return PixelArt.chain()
        }
    }

    private func syncMarbles() {
        let live = Set(model.marbles.map(\.id))
        for id in marbleNodes.keys where !live.contains(id) {
            marbleNodes[id]?.removeFromParent()
            marbleNodes[id] = nil
        }
        for marble in model.marbles {
            let node = marbleNodes[marble.id] ?? {
                let created = SKSpriteNode(texture: PixelArt.marble(marble.color), size: CGSize(width: cell * 0.38, height: cell * 0.38))
                created.zPosition = 21
                marbleNode.addChild(created)
                return created
            }()
            node.position = scenePoint(x: marble.x, y: marble.y)
            marbleNodes[marble.id] = node
        }
    }

    private func syncPreview() {
        guard model.mode == .edit, let kind = model.dragKind ?? model.selectedTray, kind != .chain, let point = model.dragPoint else {
            previewNode.isHidden = true
            return
        }
        guard let grid = cell(atViewPoint: point) else {
            previewNode.isHidden = true
            return
        }
        let preview = model.board.placementPreview(kind, origin: grid)
        previewNode.isHidden = false
        previewNode.texture = texture(for: PlacedPart(id: 0, kind: kind, origin: grid, facing: .south))
        let size = kind.size
        previewNode.size = CGSize(width: cell * CGFloat(max(size.width, 1)), height: cell * CGFloat(max(size.height, 1)))
        previewNode.position = CGPoint(
            x: origin.x + (CGFloat(grid.x) + CGFloat(max(size.width, 1)) / 2) * cell,
            y: origin.y + (CGFloat(Grid.rows) - CGFloat(grid.y) - CGFloat(max(size.height, 1)) / 2) * cell
        )
        previewNode.color = preview.isValid ? GamePalette.ledGreen : GamePalette.ledRed
        previewNode.colorBlendFactor = 0.45
    }

    private func center(of point: GridPoint) -> CGPoint {
        CGPoint(x: (CGFloat(point.x) + 0.5) * cell, y: (CGFloat(Grid.rows - 1 - point.y) + 0.5) * cell)
    }

    private func center(of part: PlacedPart) -> CGPoint {
        let size = part.kind.size
        return CGPoint(
            x: (CGFloat(part.origin.x) + CGFloat(size.width) / 2) * cell,
            y: (CGFloat(Grid.rows) - CGFloat(part.origin.y) - CGFloat(size.height) / 2) * cell
        )
    }

    private func scenePoint(x: Double, y: Double) -> CGPoint {
        CGPoint(
            x: origin.x + CGFloat(x) * cell,
            y: origin.y + (CGFloat(Grid.rows) - CGFloat(y)) * cell
        )
    }
}
