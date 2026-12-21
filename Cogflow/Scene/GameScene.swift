import GameCore
import SpriteKit
import UIKit

final class GameScene: SKScene {
    private let model: GameModel
    private let boardNode = SKNode()
    private let marbleNode = SKNode()
    private let previewNode = SKSpriteNode()
    private let hintNode = SKNode()
    private var partNodes: [Int: SKSpriteNode] = [:]
    private var marbleNodes: [Int: SKSpriteNode] = [:]
    private var chainNodes: [SKSpriteNode] = []
    private var lastTime: TimeInterval?
    private var visualTime: TimeInterval = 0
    private var beltFrame = 0
    private var beltTimer: Double = 0
    private var layout = BoardLayout.fit(viewWidth: 390, viewHeight: 844)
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
            previewNode.alpha = 0.85
            addChild(previewNode)
            hintNode.zPosition = 6
            addChild(hintNode)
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
        visualTime += raw
        model.tick(deltaTime: raw)
        beltTimer += raw
        if beltTimer > 0.12 {
            beltTimer = 0
            beltFrame = (beltFrame + 1) % 4
        }
        syncParts()
        syncMarbles()
        syncPreview()
        syncHints()
        syncChainHighlights()
    }

    func cell(atViewPoint point: CGPoint) -> GridPoint? {
        layout.cell(atViewX: Double(point.x), y: Double(point.y)).map { GridPoint($0.x, $0.y) }
    }

    private func layoutBoard() {
        layout = BoardLayout.fit(viewWidth: Double(size.width), viewHeight: Double(size.height))
        cell = CGFloat(layout.cell)
        origin = CGPoint(x: layout.originX, y: layout.originY)
        boardNode.position = origin
        hintNode.position = origin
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
        node.alpha = (model.movingPartID == part.id && model.dragPoint != nil) ? 0.35 : 1
        if part.kind.isCogLike, let spin = model.power.spin(for: part.id), spin.rpm > 0, !spin.jammed {
            let turns = CGFloat(visualTime * spin.rpm / 60.0)
            node.zRotation = turns * .pi * 2 * CGFloat(spin.direction) * -1
            node.color = GamePalette.ledGreen
            node.colorBlendFactor = 0.22
        } else if part.kind.isCogLike {
            node.colorBlendFactor = 0
        }
        if model.hud.selectedPartID == part.id || model.pendingChainID == part.id {
            node.color = GamePalette.brassLight
            node.colorBlendFactor = 0.35
        }
        if part.kind == .motor {
            let spinning = (model.power.spin(for: part.id)?.rpm ?? 0) > 0 && model.power.hasJam == false
            node.color = model.power.hasJam ? GamePalette.ledRed : (spinning ? GamePalette.ledGreen : GamePalette.steel)
            node.colorBlendFactor = 0.28
        }
        if part.kind.isConveyor, model.power.conveyor(for: part.id)?.powered == true {
            node.color = GamePalette.ledGreen
            node.colorBlendFactor = 0.18
        }
    }

    private func texture(for part: PlacedPart) -> SKTexture {
        switch part.kind {
        case .motor: return PixelArt.motor()
        case .smallCog: return PixelArt.cog(large: false)
        case .largeCog: return PixelArt.cog(large: true)
        case .conveyor2:
            let powered = model.power.conveyor(for: part.id)?.powered == true
            return PixelArt.conveyor(length: 2, frame: powered ? beltFrame : 0)
        case .conveyor3:
            let powered = model.power.conveyor(for: part.id)?.powered == true
            return PixelArt.conveyor(length: 3, frame: powered ? beltFrame : 0)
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
        guard model.mode == .edit, model.showsDragPreview, let point = model.dragPoint, model.dragKind != nil else {
            previewNode.isHidden = true
            return
        }
        guard let hover = cell(atViewPoint: point) else {
            previewNode.isHidden = true
            return
        }

        let kind: PartKind
        let originCell: GridPoint
        let ignoring: Int?
        if let movingID = model.movingPartID, let part = model.board.part(id: movingID) {
            kind = part.kind
            originCell = GridPoint(hover.x - model.grabOffset.x, hover.y - model.grabOffset.y)
            ignoring = movingID
        } else if let dragKind = model.dragKind, dragKind != .chain {
            kind = dragKind
            originCell = hover
            ignoring = nil
        } else {
            previewNode.isHidden = true
            return
        }

        let preview = model.board.placementPreview(kind, origin: originCell, ignoring: ignoring)
        previewNode.isHidden = false
        let facing = model.board.part(id: ignoring ?? -1)?.facing ?? kind.defaultFacing
        previewNode.texture = texture(for: PlacedPart(id: 0, kind: kind, origin: originCell, facing: facing))
        let size = kind.size
        previewNode.size = CGSize(width: cell * CGFloat(max(size.width, 1)), height: cell * CGFloat(max(size.height, 1)))
        previewNode.position = CGPoint(
            x: origin.x + (CGFloat(originCell.x) + CGFloat(max(size.width, 1)) / 2) * cell,
            y: origin.y + (CGFloat(Grid.rows) - CGFloat(originCell.y) - CGFloat(max(size.height, 1)) / 2) * cell
        )
        previewNode.color = preview.isValid ? GamePalette.ledGreen : GamePalette.ledRed
        previewNode.colorBlendFactor = 0.45
        previewNode.alpha = 0.9
    }

    private func syncHints() {
        hintNode.removeAllChildren()
        guard model.mode == .edit else { return }
        let placedPlayerParts = model.board.parts.contains { !$0.isFixture }
        guard !placedPlayerParts else { return }
        for origin in model.level.hintOrigins {
            let pulse = 0.35 + 0.25 * sin(visualTime * 4)
            let marker = SKSpriteNode(color: GamePalette.brassLight, size: CGSize(width: cell * 0.86, height: cell * 0.86))
            marker.alpha = pulse
            marker.position = center(of: origin)
            marker.zPosition = 6
            hintNode.addChild(marker)
        }
    }

    private func syncChainHighlights() {
        guard model.chainMode || model.selectedTray == .chain else { return }
        let targets: [PlacedPart]
        if let pending = model.pendingChainID {
            targets = model.board.validChainTargets(from: pending)
        } else {
            targets = model.board.beltLinkableParts()
        }
        for part in targets {
            guard let node = partNodes[part.id] else { continue }
            node.color = GamePalette.ledGreen
            node.colorBlendFactor = 0.4
        }
    }

    private func center(of point: GridPoint) -> CGPoint {
        let mapped = layout.center(of: point)
        return CGPoint(x: mapped.x - layout.originX, y: mapped.y - layout.originY)
    }

    private func center(of part: PlacedPart) -> CGPoint {
        let mapped = layout.center(of: part)
        return CGPoint(x: mapped.x - layout.originX, y: mapped.y - layout.originY)
    }

    private func scenePoint(x: Double, y: Double) -> CGPoint {
        let mapped = layout.scenePoint(gridX: x, gridY: y)
        return CGPoint(x: mapped.x, y: mapped.y)
    }
}
