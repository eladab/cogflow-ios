import GameCore
import SpriteKit
import UIKit

/// Full-screen scene. `update(_:)` clamps the frame delta through `GameSession`
/// and then matches nodes to that snapshot. Drawing lives here; rules do not.
final class GameScene: SKScene {
    private let model: GameModel
    private let world = SKNode()
    private let background = SKSpriteNode()
    private let horizon = SKShapeNode()
    private let ring = SKShapeNode()
    private let core = SKNode()
    private let playerNode = SKShapeNode()
    private var bodyNodes: [Int: SKShapeNode] = [:]
    private var stars: [Star] = []
    private var starNodes: [SKShapeNode] = []
    private var spark: SKTexture?
    private var lastTime: TimeInterval?
    private var trailTimer = 0.0
    private var touchOrigin: CGPoint?
    private var dragged = false

    init(model: GameModel, size: CGSize) {
        self.model = model
        super.init(size: size)
        scaleMode = .resizeFill
        anchorPoint = CGPoint(x: 0.5, y: 0.5)
        backgroundColor = GamePalette.ink
    }

    required init?(coder aDecoder: NSCoder) {
        nil
    }

    override func didMove(to view: SKView) {
        view.preferredFramesPerSecond = 60
        view.ignoresSiblingOrder = true
        view.isMultipleTouchEnabled = false
        if world.parent == nil {
            build()
        }
        layout()
    }

    override func didChangeSize(_ oldSize: CGSize) {
        guard world.parent != nil else { return }
        layout()
    }

    override func update(_ currentTime: TimeInterval) {
        let raw: Double
        if let lastTime {
            raw = currentTime - lastTime
        } else {
            raw = 0
        }
        self.lastTime = currentTime

        guard world.parent != nil else { return }
        model.tick(deltaTime: raw)
        let session = model.simulation.session
        present(session.events)
        syncPlayer(session)
        syncBodies(session)
        let step = raw.isFinite && raw > 0 ? min(raw, session.config.maxDelta) : 0
        updateTrail(session: session, dt: step)
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = touches.first else { return }
        touchOrigin = touch.location(in: self)
        dragged = false
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = touches.first, let origin = touchOrigin else { return }
        let location = touch.location(in: self)
        guard hypot(location.x - origin.x, location.y - origin.y) > 8 else { return }
        guard let angle = steerAngle(at: location) else { return }
        dragged = true
        model.steer(to: angle)
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        defer {
            touchOrigin = nil
            dragged = false
        }
        guard model.simulation.session.phase == .playing else { return }
        if dragged {
            model.releaseSteer()
        } else {
            model.flip()
            Haptics.flip()
        }
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        model.releaseSteer()
        touchOrigin = nil
        dragged = false
    }

    private func build() {
        spark = sparkTexture()
        background.texture = gradientTexture()
        background.zPosition = 0
        addChild(background)

        world.zPosition = 1
        addChild(world)

        var generator = SeededGenerator(seed: 7)
        stars = (0..<32).map { _ in
            let angle = generator.nextUnitInterval() * Angle.tau
            let distance = 0.18 + generator.nextUnitInterval() * 0.95
            return Star(
                unitX: CGFloat(cos(angle) * distance),
                unitY: CGFloat(sin(angle) * distance),
                alpha: CGFloat(0.15 + generator.nextUnitInterval() * 0.45),
                radius: CGFloat(0.7 + generator.nextUnitInterval() * 1.1)
            )
        }
        starNodes = stars.map { star in
            let node = SKShapeNode(circleOfRadius: star.radius)
            node.fillColor = GamePalette.cream.withAlphaComponent(star.alpha)
            node.strokeColor = .clear
            node.zPosition = 1
            world.addChild(node)
            return node
        }

        horizon.strokeColor = GamePalette.cream.withAlphaComponent(0.08)
        horizon.fillColor = .clear
        horizon.lineWidth = 1
        horizon.zPosition = 2
        world.addChild(horizon)

        ring.strokeColor = GamePalette.cream.withAlphaComponent(0.28)
        ring.fillColor = .clear
        ring.lineWidth = 1.5
        ring.isAntialiased = true
        ring.zPosition = 3
        world.addChild(ring)

        core.zPosition = 4
        world.addChild(core)
        let pulse = SKAction.repeatForever(SKAction.sequence([
            .scale(to: 1.06, duration: 0.9),
            .scale(to: 1.0, duration: 0.9)
        ]))
        pulse.timingMode = .easeInEaseOut
        core.run(pulse, withKey: "pulse")

        playerNode.path = chevronPath()
        playerNode.fillColor = GamePalette.mint
        playerNode.strokeColor = GamePalette.cream.withAlphaComponent(0.9)
        playerNode.lineWidth = 1.25
        playerNode.isAntialiased = true
        playerNode.zPosition = 6
        world.addChild(playerNode)
    }

    private func layout() {
        guard size.width > 1, size.height > 1 else { return }
        background.size = CGSize(width: size.width + 4, height: size.height + 4)
        let scale = unitScale
        let config = model.simulation.session.config

        let horizonRadius = CGFloat(config.spawnRadius) * scale
        horizon.path = CGPath(
            ellipseIn: CGRect(x: -horizonRadius, y: -horizonRadius, width: horizonRadius * 2, height: horizonRadius * 2),
            transform: nil
        )

        let ringRadius = CGFloat(config.orbitRadius) * scale
        ring.path = CGPath(
            ellipseIn: CGRect(x: -ringRadius, y: -ringRadius, width: ringRadius * 2, height: ringRadius * 2),
            transform: nil
        )

        core.removeAllChildren()
        let glowRadius = 36 * max(scale, 0.65)
        let bodyRadius = 16 * max(scale, 0.65)
        let hotRadius = 6 * max(scale, 0.65)
        core.addChild(disc(radius: glowRadius, color: GamePalette.gold.withAlphaComponent(0.16)))
        core.addChild(disc(radius: bodyRadius, color: GamePalette.gold))
        core.addChild(disc(radius: hotRadius, color: GamePalette.cream))

        let half = min(size.width, size.height) * 0.5
        for (star, node) in zip(stars, starNodes) {
            node.position = CGPoint(x: star.unitX * half, y: star.unitY * half)
        }
    }

    private func syncPlayer(_ session: GameSession) {
        playerNode.position = point(angle: session.player.angle, radius: session.config.orbitRadius)
        let turn = session.player.direction >= 0 ? 1.0 : -1.0
        playerNode.zRotation = CGFloat(session.player.angle + turn * .pi / 2)
        playerNode.alpha = session.phase == .ready ? 0.8 : 1
    }

    private func syncBodies(_ session: GameSession) {
        let live = Set(session.bodies.map(\.id))
        let stale = bodyNodes.keys.filter { !live.contains($0) }
        for id in stale {
            bodyNodes[id]?.removeFromParent()
            bodyNodes[id] = nil
        }
        for body in session.bodies {
            let node = bodyNodes[body.id] ?? makeBodyNode(body)
            node.position = point(angle: body.angle, radius: body.radius)
            node.zRotation = CGFloat(session.elapsed * 0.8) + CGFloat(body.id)
            bodyNodes[body.id] = node
        }
    }

    private func present(_ events: [GameEvent]) {
        guard !events.isEmpty else { return }
        var collected = false
        var crashed = false
        for event in events {
            switch event {
            case let .collected(id, points):
                collected = true
                let position = bodyNodes[id]?.position ?? playerNode.position
                burst(at: position, color: GamePalette.cream, count: 14)
                float(points: points, at: position)
            case let .crashed(id):
                crashed = true
                crashEffect(at: bodyNodes[id]?.position ?? playerNode.position)
            case .missed, .dodged:
                break
            }
        }
        if crashed {
            Haptics.crash()
        } else if collected {
            Haptics.collect()
        }
    }

    private func updateTrail(session: GameSession, dt: Double) {
        guard session.phase == .playing else { return }
        trailTimer += dt
        guard trailTimer >= 0.04 else { return }
        trailTimer = 0
        let dot = SKShapeNode(circleOfRadius: 3)
        dot.fillColor = GamePalette.mint.withAlphaComponent(0.45)
        dot.strokeColor = .clear
        dot.position = playerNode.position
        dot.zPosition = 5
        world.addChild(dot)
        dot.run(.sequence([
            .group([
                .fadeOut(withDuration: 0.32),
                .scale(to: 0.2, duration: 0.32)
            ]),
            .removeFromParent()
        ]))
    }

    private func makeBodyNode(_ body: OrbitBody) -> SKShapeNode {
        let node = SKShapeNode()
        switch body.kind {
        case .shard:
            node.path = diamondPath()
            node.fillColor = GamePalette.cream
            node.strokeColor = GamePalette.gold
        case .hazard:
            node.path = starPath()
            node.fillColor = GamePalette.cinder
            node.strokeColor = GamePalette.cream.withAlphaComponent(0.85)
        }
        node.lineWidth = 1.25
        node.isAntialiased = true
        node.zPosition = 5
        world.addChild(node)
        return node
    }

    private func burst(at position: CGPoint, color: SKColor, count: Int) {
        guard let spark else { return }
        let emitter = SKEmitterNode()
        emitter.particleTexture = spark
        emitter.particleBirthRate = 500
        emitter.numParticlesToEmit = count
        emitter.particleLifetime = 0.38
        emitter.particleLifetimeRange = 0.12
        emitter.particleSpeed = 120
        emitter.particleSpeedRange = 48
        emitter.particleAlpha = 0.95
        emitter.particleAlphaSpeed = -2.4
        emitter.particleScale = 0.22
        emitter.particleScaleRange = 0.1
        emitter.particleScaleSpeed = -0.3
        emitter.particleColor = color
        emitter.particleColorBlendFactor = 1
        emitter.emissionAngleRange = .pi * 2
        emitter.particleBlendMode = .add
        emitter.position = position
        emitter.zPosition = 9
        world.addChild(emitter)
        emitter.run(.sequence([.wait(forDuration: 0.7), .removeFromParent()]))
    }

    private func float(points: Int, at position: CGPoint) {
        let label = SKLabelNode(text: "+\(points)")
        label.fontName = UIFont.systemFont(ofSize: 16, weight: .bold).fontName
        label.fontSize = 16
        label.fontColor = GamePalette.cream
        label.position = CGPoint(x: position.x, y: position.y + 16)
        label.zPosition = 10
        label.horizontalAlignmentMode = .center
        label.verticalAlignmentMode = .center
        world.addChild(label)
        label.run(.sequence([
            .group([
                .moveBy(x: 0, y: 26, duration: 0.42),
                .fadeOut(withDuration: 0.42)
            ]),
            .removeFromParent()
        ]))
    }

    private func crashEffect(at position: CGPoint) {
        burst(at: position, color: GamePalette.cinder, count: 26)
        burst(at: .zero, color: GamePalette.gold, count: 12)
        let flash = SKSpriteNode(color: GamePalette.cinder, size: CGSize(width: size.width * 2, height: size.height * 2))
        flash.alpha = 0
        flash.zPosition = 20
        flash.blendMode = .add
        addChild(flash)
        flash.run(.sequence([
            .fadeAlpha(to: 0.38, duration: 0.04),
            .fadeOut(withDuration: 0.32),
            .removeFromParent()
        ]))
        let kicks: [(CGFloat, CGFloat)] = [(8, 3), (-7, -2), (4, -4), (-3, 2), (0, 0)]
        world.run(.sequence(kicks.map { .move(to: CGPoint(x: $0.0, y: $0.1), duration: 0.032) }))
    }

    private func steerAngle(at location: CGPoint) -> Double? {
        guard hypot(location.x, location.y) > 24 else { return nil }
        return Double(atan2(location.y, location.x))
    }

    private var unitScale: CGFloat {
        let span = CGFloat(model.simulation.session.config.spawnRadius) * 2 + 36
        let side = min(size.width, size.height)
        guard span > 1, side > 1 else { return 1 }
        return side / span
    }

    private func point(angle: Double, radius: Double) -> CGPoint {
        let distance = CGFloat(radius) * unitScale
        return CGPoint(x: CGFloat(cos(angle)) * distance, y: CGFloat(sin(angle)) * distance)
    }

    private func disc(radius: CGFloat, color: UIColor) -> SKShapeNode {
        let node = SKShapeNode(circleOfRadius: radius)
        node.fillColor = color
        node.strokeColor = .clear
        node.isAntialiased = true
        return node
    }

    private func gradientTexture() -> SKTexture {
        let side: CGFloat = 64
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: side, height: side))
        let image = renderer.image { context in
            let colors = [GamePalette.inkLifted.cgColor, GamePalette.ink.cgColor, GamePalette.inkDeep.cgColor] as CFArray
            let locations: [CGFloat] = [0, 0.42, 1]
            guard let gradient = CGGradient(
                colorsSpace: CGColorSpaceCreateDeviceRGB(),
                colors: colors,
                locations: locations
            ) else { return }
            context.cgContext.drawRadialGradient(
                gradient,
                startCenter: CGPoint(x: side / 2, y: side / 2),
                startRadius: 0,
                endCenter: CGPoint(x: side / 2, y: side / 2),
                endRadius: side * 0.75,
                options: [.drawsAfterEndLocation]
            )
        }
        let texture = SKTexture(image: image)
        texture.filteringMode = .linear
        return texture
    }

    private func sparkTexture() -> SKTexture {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 16, height: 16))
        let image = renderer.image { context in
            context.cgContext.setFillColor(UIColor.white.cgColor)
            context.cgContext.fillEllipse(in: CGRect(x: 1, y: 1, width: 14, height: 14))
        }
        let texture = SKTexture(image: image)
        texture.filteringMode = .linear
        return texture
    }

    private func chevronPath() -> CGPath {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: 15, y: 0))
        path.addLine(to: CGPoint(x: -11, y: 8))
        path.addLine(to: CGPoint(x: -5, y: 0))
        path.addLine(to: CGPoint(x: -11, y: -8))
        path.closeSubpath()
        return path
    }

    private func diamondPath() -> CGPath {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: 0, y: 12))
        path.addLine(to: CGPoint(x: 8, y: 0))
        path.addLine(to: CGPoint(x: 0, y: -12))
        path.addLine(to: CGPoint(x: -8, y: 0))
        path.closeSubpath()
        return path
    }

    private func starPath() -> CGPath {
        let path = CGMutablePath()
        for index in 0..<8 {
            let radius: CGFloat = index.isMultiple(of: 2) ? 13 : 5
            let angle = CGFloat(index) * .pi / 4 - .pi / 2
            let point = CGPoint(x: cos(angle) * radius, y: sin(angle) * radius)
            if index == 0 {
                path.move(to: point)
            } else {
                path.addLine(to: point)
            }
        }
        path.closeSubpath()
        return path
    }
}

private struct Star {
    var unitX: CGFloat
    var unitY: CGFloat
    var alpha: CGFloat
    var radius: CGFloat
}
