import SpriteKit
import UIKit

// MARK: - 弹珠节点（支持 5 种程序化皮肤与尾迹特效）
final class CyberBallNode: SKNode {
    let radius: CGFloat
    let skin: BallSkin
    let sprite: SKSpriteNode
    let halo: SKSpriteNode
    private var trailEmitter: SKEmitterNode?
    var isCapturedInPortal = false
    var lastSpinnerHitTime: TimeInterval = 0
    var lastOrbitBoostTime: TimeInterval = 0

    init(skin: BallSkin, radius: CGFloat = 10.5) {
        self.skin = skin
        self.radius = radius

        let tex = ProceduralTextures.ballTexture(for: skin, radius: radius)
        self.sprite = SKSpriteNode(texture: tex, size: CGSize(width: radius * 2, height: radius * 2))
        self.halo = SKSpriteNode(
            texture: ProceduralTextures.radialGlow(color: UIColor(skin.primaryColor), size: 48),
            size: CGSize(width: radius * 4.4, height: radius * 4.4)
        )
        super.init()

        self.name = "pinball"
        self.zPosition = 20

        halo.blendMode = .add
        halo.alpha = 0.58
        addChild(halo)
        addChild(sprite)

        setupPhysics()
    }

    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setupPhysics() {
        let body = SKPhysicsBody(circleOfRadius: radius)
        body.mass = 0.14
        body.restitution = 0.48
        body.friction = 0.04
        body.linearDamping = 0.05
        body.angularDamping = 0.12
        body.usesPreciseCollisionDetection = true
        body.categoryBitMask = PhysicsCategory.ball
        body.collisionBitMask = PhysicsCategory.wall | PhysicsCategory.flipper | PhysicsCategory.bumper |
            PhysicsCategory.slingshot | PhysicsCategory.dropTarget | PhysicsCategory.boss |
            PhysicsCategory.plungerWall | PhysicsCategory.ball
        body.contactTestBitMask = PhysicsCategory.flipper | PhysicsCategory.bumper | PhysicsCategory.slingshot | PhysicsCategory.dropTarget |
            PhysicsCategory.drain | PhysicsCategory.portalIn | PhysicsCategory.spinner |
            PhysicsCategory.orbitBoost | PhysicsCategory.cybLane | PhysicsCategory.kickback |
            PhysicsCategory.boss | PhysicsCategory.ballSave | PhysicsCategory.oneWayGate
        self.physicsBody = body
    }

    func attachTrail(to targetScene: SKNode) {
        let emitter = SKEmitterNode()
        emitter.targetNode = targetScene
        emitter.zPosition = 15
        emitter.particleBlendMode = .add

        switch skin {
        case .cyberCore:
            emitter.particleTexture = ProceduralTextures.radialGlow(color: UIColor(skin.primaryColor), size: 24)
            emitter.particleBirthRate = 55
            emitter.particleLifetime = 0.28
            emitter.particleSize = CGSize(width: 14, height: 14)
            emitter.particleScaleSpeed = -2.8
            emitter.particleAlpha = 0.6
            emitter.particleAlphaSpeed = -2.2
            emitter.particleColor = UIColor(skin.primaryColor)
        case .plasmaSpark:
            emitter.particleTexture = ProceduralTextures.radialGlow(color: UIColor(skin.primaryColor), size: 20)
            emitter.particleBirthRate = 75
            emitter.particleLifetime = 0.24
            emitter.particleSize = CGSize(width: 12, height: 12)
            emitter.particleSpeed = 35
            emitter.particleSpeedRange = 25
            emitter.emissionAngleRange = .pi * 2
            emitter.particleScaleSpeed = -2.5
            emitter.particleAlpha = 0.85
            emitter.particleAlphaSpeed = -3.2
            emitter.particleColor = UIColor(skin.primaryColor)
        case .matrixGlitch:
            emitter.particleTexture = ProceduralTextures.pixelSquare(color: UIColor(skin.primaryColor), size: 12)
            emitter.particleBirthRate = 48
            emitter.particleLifetime = 0.34
            emitter.particleSize = CGSize(width: 8, height: 8)
            emitter.particlePositionRange = CGVector(dx: 8, dy: 8)
            emitter.particleSpeed = 12
            emitter.particleAlpha = 0.85
            emitter.particleAlphaSpeed = -2.4
            emitter.particleColor = UIColor(skin.primaryColor)
        case .solarGold:
            emitter.particleTexture = ProceduralTextures.radialGlow(color: UIColor(skin.primaryColor), size: 22)
            emitter.particleBirthRate = 65
            emitter.particleLifetime = 0.32
            emitter.particleSize = CGSize(width: 15, height: 15)
            emitter.particleSpeed = 22
            emitter.emissionAngleRange = .pi * 2
            emitter.particleScaleSpeed = -2.6
            emitter.particleAlpha = 0.78
            emitter.particleAlphaSpeed = -2.4
            emitter.particleColor = UIColor(skin.primaryColor)
        case .voidPhantom:
            emitter.particleTexture = ProceduralTextures.radialGlow(color: UIColor(skin.primaryColor), size: 28)
            emitter.particleBirthRate = 40
            emitter.particleLifetime = 0.42
            emitter.particleSize = CGSize(width: 20, height: 20)
            emitter.particleScaleSpeed = -1.6
            emitter.particleAlpha = 0.52
            emitter.particleAlphaSpeed = -1.25
            emitter.particleColor = UIColor(skin.primaryColor)
        }

        addChild(emitter)
        self.trailEmitter = emitter
    }

    func setTrailPaused(_ paused: Bool) {
        trailEmitter?.particleBirthRate = paused ? 0 : (skin == .plasmaSpark ? 75 : 55)
    }
}

// MARK: - 高光能量挡板
final class CyberFlipperNode: SKNode {
    let isLeft: Bool
    let length: CGFloat
    let restAngle: CGFloat
    let activeAngle: CGFloat
    private let shapeNode: SKShapeNode
    private let coreLine: SKShapeNode
    var isPressed = false
    private(set) var lastFlipUpTime: TimeInterval = 0

    init(isLeft: Bool, length: CGFloat = 68) {
        self.isLeft = isLeft
        self.length = length
        self.restAngle = isLeft ? -0.46 : 0.46
        self.activeAngle = isLeft ? 0.52 : -0.52

        let dir: CGFloat = isLeft ? 1 : -1
        let baseR: CGFloat = 9.5
        let tipR: CGFloat = 5.5

        let path = CGMutablePath()
        path.addArc(center: .zero, radius: baseR, startAngle: .pi * 0.5, endAngle: .pi * 1.5, clockwise: !isLeft)
        path.addArc(center: CGPoint(x: dir * length, y: 0), radius: tipR, startAngle: .pi * 1.5, endAngle: .pi * 0.5, clockwise: !isLeft)
        path.closeSubpath()

        shapeNode = SKShapeNode(path: path)
        shapeNode.fillColor = UIColor(red: 0.08, green: 0.14, blue: 0.28, alpha: 0.96)
        shapeNode.strokeColor = isLeft ? UIColor(red: 0.0, green: 0.95, blue: 1.0, alpha: 1.0) : UIColor(red: 1.0, green: 0.2, blue: 0.72, alpha: 1.0)
        shapeNode.lineWidth = 2.6
        shapeNode.glowWidth = 4.0

        let innerPath = CGMutablePath()
        innerPath.move(to: CGPoint(x: dir * 4, y: 0))
        innerPath.addLine(to: CGPoint(x: dir * (length - 4), y: 0))
        coreLine = SKShapeNode(path: innerPath)
        coreLine.strokeColor = UIColor.white.withAlphaComponent(0.92)
        coreLine.lineWidth = 2.4
        coreLine.glowWidth = 2.0

        super.init()
        self.zPosition = 18
        self.zRotation = restAngle

        addChild(shapeNode)
        addChild(coreLine)

        let body = SKPhysicsBody(polygonFrom: path)
        body.isDynamic = false
        body.restitution = 0.55
        body.friction = 0.08
        body.usesPreciseCollisionDetection = true
        body.categoryBitMask = PhysicsCategory.flipper
        body.collisionBitMask = PhysicsCategory.ball
        body.contactTestBitMask = PhysicsCategory.ball
        self.physicsBody = body
    }

    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func setPressed(_ pressed: Bool, tilted: Bool) {
        let effectivePressed = pressed && !tilted
        guard effectivePressed != isPressed else { return }
        isPressed = effectivePressed
        if effectivePressed {
            lastFlipUpTime = CACurrentMediaTime()
        }

        removeAction(forKey: "flip")
        let target = effectivePressed ? activeAngle : restAngle
        let duration: TimeInterval = effectivePressed ? 0.055 : 0.085
        let rotate = SKAction.rotate(toAngle: target, duration: duration, shortestUnitArc: true)
        rotate.timingMode = effectivePressed ? .easeOut : .easeIn
        run(rotate, withKey: "flip")

        shapeNode.glowWidth = effectivePressed ? 8.5 : 4.0
        shapeNode.fillColor = effectivePressed
            ? (isLeft ? UIColor(red: 0.0, green: 0.45, blue: 0.65, alpha: 0.98) : UIColor(red: 0.58, green: 0.08, blue: 0.42, alpha: 0.98))
            : UIColor(red: 0.08, green: 0.14, blue: 0.28, alpha: 0.96)
    }

    func setTiltLocked(_ locked: Bool) {
        shapeNode.strokeColor = locked
            ? UIColor.red.withAlphaComponent(0.8)
            : (isLeft ? UIColor(red: 0.0, green: 0.95, blue: 1.0, alpha: 1.0) : UIColor(red: 1.0, green: 0.2, blue: 0.72, alpha: 1.0))
        if locked {
            setPressed(false, tilted: true)
        }
    }
}

// MARK: - 高弹性核心反应堆 Bumper
final class CyberBumperNode: SKNode {
    let radius: CGFloat
    private let outerRing: SKShapeNode
    private let innerCore: SKShapeNode
    private let palette: [UIColor] = [
        UIColor(red: 0.0, green: 0.96, blue: 1.0, alpha: 1),
        UIColor(red: 1.0, green: 0.16, blue: 0.7, alpha: 1),
        UIColor(red: 1.0, green: 0.8, blue: 0.12, alpha: 1),
        UIColor(red: 0.25, green: 1.0, blue: 0.45, alpha: 1)
    ]
    private var colorIndex: Int

    init(radius: CGFloat = 23, initialColorIndex: Int = 0) {
        self.radius = radius
        self.colorIndex = initialColorIndex % 4
        let color = palette[self.colorIndex]

        outerRing = SKShapeNode(circleOfRadius: radius)
        outerRing.fillColor = color.withAlphaComponent(0.22)
        outerRing.strokeColor = color
        outerRing.lineWidth = 3.0
        outerRing.glowWidth = 5.0

        innerCore = SKShapeNode(circleOfRadius: radius * 0.52)
        innerCore.fillColor = UIColor.white.withAlphaComponent(0.9)
        innerCore.strokeColor = color
        innerCore.lineWidth = 2.0
        innerCore.glowWidth = 3.0

        super.init()
        self.name = "bumper"
        self.zPosition = 12

        addChild(outerRing)
        addChild(innerCore)

        let body = SKPhysicsBody(circleOfRadius: radius)
        body.isDynamic = false
        body.restitution = 1.28
        body.friction = 0.0
        body.categoryBitMask = PhysicsCategory.bumper
        body.collisionBitMask = PhysicsCategory.ball
        body.contactTestBitMask = PhysicsCategory.ball
        self.physicsBody = body
    }

    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func triggerHit(in parentScene: SKNode) {
        colorIndex = (colorIndex + 1) % palette.count
        let newColor = palette[colorIndex]
        outerRing.strokeColor = newColor
        outerRing.fillColor = newColor.withAlphaComponent(0.35)
        innerCore.strokeColor = newColor

        let pulse = SKAction.sequence([
            SKAction.scale(to: 1.28, duration: 0.055),
            SKAction.scale(to: 1.0, duration: 0.11)
        ])
        run(pulse)

        // 扩散冲击波圆环
        let wave = SKShapeNode(circleOfRadius: radius)
        wave.position = position
        wave.strokeColor = newColor
        wave.fillColor = .clear
        wave.lineWidth = 2.5
        wave.glowWidth = 4.0
        wave.zPosition = 11
        parentScene.addChild(wave)

        let expand = SKAction.group([
            SKAction.scale(to: 2.35, duration: 0.28),
            SKAction.fadeOut(withDuration: 0.28)
        ])
        wave.run(SKAction.sequence([expand, SKAction.removeFromParent()]))
    }
}

// MARK: - 可击倒骇客靶板 Drop Target
final class CyberDropTargetNode: SKNode {
    let index: Int
    private let bar: SKShapeNode
    private(set) var isDown = false

    init(index: Int, width: CGFloat = 10, height: CGFloat = 32) {
        self.index = index
        bar = SKShapeNode(rectOf: CGSize(width: width, height: height), cornerRadius: 3)
        bar.fillColor = UIColor(red: 0.15, green: 1.0, blue: 0.45, alpha: 0.9)
        bar.strokeColor = UIColor.white
        bar.lineWidth = 1.5
        bar.glowWidth = 4.0

        super.init()
        self.name = "dropTarget_\(index)"
        self.zPosition = 12
        addChild(bar)

        let body = SKPhysicsBody(rectangleOf: CGSize(width: width, height: height))
        body.isDynamic = false
        body.restitution = 0.72
        body.categoryBitMask = PhysicsCategory.dropTarget
        body.collisionBitMask = PhysicsCategory.ball
        body.contactTestBitMask = PhysicsCategory.ball
        self.physicsBody = body
    }

    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func knockDown() {
        guard !isDown else { return }
        isDown = true
        physicsBody?.categoryBitMask = PhysicsCategory.none
        physicsBody?.collisionBitMask = PhysicsCategory.none

        bar.fillColor = UIColor.darkGray.withAlphaComponent(0.35)
        bar.strokeColor = UIColor(red: 0.2, green: 0.5, blue: 0.35, alpha: 0.5)
        bar.glowWidth = 0
        run(SKAction.scale(to: 0.65, duration: 0.1))
    }

    func resetUp() {
        isDown = false
        physicsBody?.categoryBitMask = PhysicsCategory.dropTarget
        physicsBody?.collisionBitMask = PhysicsCategory.ball
        bar.fillColor = UIColor(red: 0.15, green: 1.0, blue: 0.45, alpha: 0.9)
        bar.strokeColor = UIColor.white
        bar.glowWidth = 4.0
        run(SKAction.scale(to: 1.0, duration: 0.16))
    }
}

// MARK: - 霓虹风车机构 Spinner
final class CyberSpinnerNode: SKNode {
    private let blade: SKShapeNode
    private let frameNode: SKShapeNode
    private var spinVelocity: CGFloat = 0
    private var accumulatedAngle: CGFloat = 0
    var onHalfRevolution: (() -> Void)?

    init(width: CGFloat = 34) {
        frameNode = SKShapeNode(rectOf: CGSize(width: width + 8, height: 6), cornerRadius: 2)
        frameNode.fillColor = UIColor.clear
        frameNode.strokeColor = UIColor(red: 1.0, green: 0.8, blue: 0.15, alpha: 0.55)
        frameNode.lineWidth = 1.2

        blade = SKShapeNode(rectOf: CGSize(width: width, height: 8), cornerRadius: 2)
        blade.fillColor = UIColor(red: 1.0, green: 0.85, blue: 0.15, alpha: 0.95)
        blade.strokeColor = UIColor.white
        blade.lineWidth = 1.4
        blade.glowWidth = 4.0

        super.init()
        self.name = "spinner"
        self.zPosition = 14
        addChild(frameNode)
        addChild(blade)

        let body = SKPhysicsBody(rectangleOf: CGSize(width: width, height: 14))
        body.isDynamic = false
        body.categoryBitMask = PhysicsCategory.spinner
        body.collisionBitMask = PhysicsCategory.none
        body.contactTestBitMask = PhysicsCategory.ball
        self.physicsBody = body
    }

    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func triggerSpin(ballSpeed: CGFloat) {
        let boost = max(14.0, min(56.0, ballSpeed / 16.0))
        spinVelocity = max(spinVelocity, boost)
    }

    func update(dt: TimeInterval) {
        guard spinVelocity > 0.4 else {
            spinVelocity = 0
            blade.yScale = 1.0
            return
        }
        let delta = spinVelocity * CGFloat(dt)
        accumulatedAngle += delta
        blade.yScale = max(0.18, abs(cos(accumulatedAngle)))
        if accumulatedAngle >= .pi {
            accumulatedAngle -= .pi
            onHalfRevolution?()
        }
        spinVelocity *= pow(0.28, CGFloat(dt))
    }
}

// MARK: - 量子虫洞传送门节点
final class QuantumPortalNode: SKNode {
    let isEntrance: Bool
    private let vortexSprite: SKSpriteNode
    private let ring: SKShapeNode

    init(isEntrance: Bool) {
        self.isEntrance = isEntrance
        let primary = isEntrance
            ? UIColor(red: 0.65, green: 0.25, blue: 1.0, alpha: 1.0)
            : UIColor(red: 0.0, green: 0.96, blue: 1.0, alpha: 1.0)
        let secondary = isEntrance
            ? UIColor(red: 1.0, green: 0.18, blue: 0.78, alpha: 1.0)
            : UIColor(red: 0.15, green: 0.55, blue: 1.0, alpha: 1.0)

        vortexSprite = SKSpriteNode(
            texture: ProceduralTextures.portalVortexTexture(size: 72, primary: primary, secondary: secondary),
            size: CGSize(width: 52, height: 52)
        )
        vortexSprite.blendMode = .add

        ring = SKShapeNode(circleOfRadius: 21)
        ring.strokeColor = primary
        ring.fillColor = .clear
        ring.lineWidth = 2.0
        ring.glowWidth = 4.0

        super.init()
        self.zPosition = 9
        self.name = isEntrance ? "portalIn" : "portalOut"

        addChild(vortexSprite)
        addChild(ring)

        let spin = SKAction.rotate(byAngle: isEntrance ? .pi * 2 : -.pi * 2, duration: 2.2)
        vortexSprite.run(SKAction.repeatForever(spin))

        let pulse = SKAction.sequence([
            SKAction.scale(to: 1.08, duration: 0.8),
            SKAction.scale(to: 0.94, duration: 0.8)
        ])
        ring.run(SKAction.repeatForever(pulse))

        if isEntrance {
            let body = SKPhysicsBody(circleOfRadius: 17)
            body.isDynamic = false
            body.categoryBitMask = PhysicsCategory.portalIn
            body.collisionBitMask = PhysicsCategory.none
            body.contactTestBitMask = PhysicsCategory.ball
            self.physicsBody = body
        }
    }

    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func playActivationPulse() {
        run(SKAction.sequence([
            SKAction.scale(to: 1.35, duration: 0.12),
            SKAction.scale(to: 1.0, duration: 0.22)
        ]))
    }
}

// MARK: - 顶部 C / Y / B 倍率通道灯
final class CYBLaneNode: SKNode {
    let letter: String
    private let badge: SKShapeNode
    private let label: SKLabelNode
    private(set) var isLit: Bool = false

    init(letter: String) {
        self.letter = letter

        badge = SKShapeNode(circleOfRadius: 13)
        badge.fillColor = UIColor(red: 0.05, green: 0.08, blue: 0.18, alpha: 0.85)
        badge.strokeColor = UIColor(red: 0.0, green: 0.85, blue: 1.0, alpha: 0.55)
        badge.lineWidth = 1.8

        label = SKLabelNode(text: letter)
        label.fontName = "Menlo-Bold"
        label.fontSize = 14
        label.verticalAlignmentMode = .center
        label.fontColor = UIColor(red: 0.0, green: 0.85, blue: 1.0, alpha: 0.7)

        super.init()
        self.zPosition = 10
        self.name = "cyb_\(letter)"

        addChild(badge)
        addChild(label)

        let body = SKPhysicsBody(circleOfRadius: 12)
        body.isDynamic = false
        body.categoryBitMask = PhysicsCategory.cybLane
        body.collisionBitMask = PhysicsCategory.none
        body.contactTestBitMask = PhysicsCategory.ball
        self.physicsBody = body
    }

    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func setLit(_ lit: Bool) {
        isLit = lit
        if lit {
            badge.fillColor = UIColor(red: 0.0, green: 0.92, blue: 1.0, alpha: 0.95)
            badge.strokeColor = .white
            badge.glowWidth = 5.0
            label.fontColor = UIColor(red: 0.03, green: 0.04, blue: 0.1, alpha: 1.0)
        } else {
            badge.fillColor = UIColor(red: 0.05, green: 0.08, blue: 0.18, alpha: 0.85)
            badge.strokeColor = UIColor(red: 0.0, green: 0.85, blue: 1.0, alpha: 0.5)
            badge.glowWidth = 0
            label.fontColor = UIColor(red: 0.0, green: 0.85, blue: 1.0, alpha: 0.7)
        }
    }
}

// MARK: - 激光反推器 Kickback
final class KickbackNode: SKNode {
    private let beam: SKShapeNode
    private let emitterBase: SKShapeNode
    private(set) var isCharged: Bool = true

    init(width: CGFloat = 24) {
        beam = SKShapeNode(rectOf: CGSize(width: width, height: 5), cornerRadius: 2.5)
        beam.fillColor = UIColor(red: 1.0, green: 0.25, blue: 0.65, alpha: 0.95)
        beam.strokeColor = UIColor.white
        beam.lineWidth = 1.0
        beam.glowWidth = 5.0

        emitterBase = SKShapeNode(rectOf: CGSize(width: width + 4, height: 8), cornerRadius: 2)
        emitterBase.position = CGPoint(x: 0, y: -12)
        emitterBase.fillColor = UIColor(red: 0.12, green: 0.16, blue: 0.28, alpha: 0.95)
        emitterBase.strokeColor = UIColor(red: 1.0, green: 0.25, blue: 0.65, alpha: 0.9)
        emitterBase.lineWidth = 1.5

        super.init()
        self.name = "kickback"
        self.zPosition = 12
        addChild(beam)
        addChild(emitterBase)

        let body = SKPhysicsBody(rectangleOf: CGSize(width: width, height: 14))
        body.isDynamic = false
        body.categoryBitMask = PhysicsCategory.kickback
        body.collisionBitMask = PhysicsCategory.none
        body.contactTestBitMask = PhysicsCategory.ball
        self.physicsBody = body

        setCharged(true)
    }

    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func setCharged(_ charged: Bool) {
        isCharged = charged
        beam.isHidden = !charged
        emitterBase.strokeColor = charged
            ? UIColor(red: 1.0, green: 0.25, blue: 0.65, alpha: 1.0)
            : UIColor.gray.withAlphaComponent(0.5)
    }
}

// MARK: - 全息 AI Boss 节点 (Boss Raid 模式)
final class BossHologramNode: SKNode {
    private let shieldHex: SKShapeNode
    private let coreOrb: SKShapeNode
    private let eyeNode: SKShapeNode
    private let radius: CGFloat = 34

    init(stage: Int) {
        // 六边形护盾框
        let hexPath = CGMutablePath()
        for i in 0..<6 {
            let angle = CGFloat(i) * (.pi / 3.0) + .pi / 6.0
            let pt = CGPoint(x: cos(angle) * 40, y: sin(angle) * 40)
            if i == 0 { hexPath.move(to: pt) } else { hexPath.addLine(to: pt) }
        }
        hexPath.closeSubpath()

        shieldHex = SKShapeNode(path: hexPath)
        shieldHex.strokeColor = UIColor(red: 0.0, green: 0.92, blue: 1.0, alpha: 0.95)
        shieldHex.fillColor = UIColor(red: 0.0, green: 0.45, blue: 0.75, alpha: 0.22)
        shieldHex.lineWidth = 2.6
        shieldHex.glowWidth = 6.0

        coreOrb = SKShapeNode(circleOfRadius: 23)
        coreOrb.fillColor = UIColor(red: 0.22, green: 0.02, blue: 0.14, alpha: 0.95)
        coreOrb.strokeColor = UIColor(red: 1.0, green: 0.16, blue: 0.55, alpha: 1.0)
        coreOrb.lineWidth = 2.8
        coreOrb.glowWidth = 5.5

        let eyePath = CGMutablePath()
        eyePath.move(to: CGPoint(x: -12, y: 0))
        eyePath.addLine(to: CGPoint(x: 0, y: 7))
        eyePath.addLine(to: CGPoint(x: 12, y: 0))
        eyePath.addLine(to: CGPoint(x: 0, y: -7))
        eyePath.closeSubpath()
        eyeNode = SKShapeNode(path: eyePath)
        eyeNode.fillColor = UIColor(red: 1.0, green: 0.25, blue: 0.55, alpha: 1.0)
        eyeNode.strokeColor = .white
        eyeNode.lineWidth = 1.2
        eyeNode.glowWidth = 4.0

        super.init()
        self.name = "boss"
        self.zPosition = 14

        addChild(shieldHex)
        addChild(coreOrb)
        addChild(eyeNode)

        shieldHex.run(SKAction.repeatForever(SKAction.rotate(byAngle: .pi * 2, duration: 6.5)))

        let floatAnim = SKAction.sequence([
            SKAction.moveBy(x: 0, y: 5, duration: 1.2),
            SKAction.moveBy(x: 0, y: -5, duration: 1.2)
        ])
        coreOrb.run(SKAction.repeatForever(floatAnim))
        eyeNode.run(SKAction.repeatForever(floatAnim))

        let body = SKPhysicsBody(circleOfRadius: radius)
        body.isDynamic = false
        body.restitution = 1.15
        body.categoryBitMask = PhysicsCategory.boss
        body.collisionBitMask = PhysicsCategory.ball
        body.contactTestBitMask = PhysicsCategory.ball
        self.physicsBody = body
    }

    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func updateShieldVisual(hasShield: Bool) {
        shieldHex.isHidden = !hasShield
        coreOrb.strokeColor = hasShield
            ? UIColor(red: 1.0, green: 0.4, blue: 0.7, alpha: 0.7)
            : UIColor(red: 1.0, green: 0.1, blue: 0.35, alpha: 1.0)
        coreOrb.glowWidth = hasShield ? 3.5 : 8.5
    }

    func flashHit(shieldBroken: Bool) {
        run(SKAction.sequence([
            SKAction.scale(to: 1.18, duration: 0.05),
            SKAction.scale(to: 1.0, duration: 0.12)
        ]))
        if shieldBroken {
            updateShieldVisual(hasShield: false)
        }
    }
}

// MARK: - 程序化动态背景层（支持 3 大主题与 Overdrive 狂暴光效）
final class CyberBackgroundLayer: SKNode {
    private let sceneSize: CGSize
    private let theme: BackgroundTheme
    private var gridLinesNode: SKNode?
    private var gridScrollPhase: CGFloat = 0
    private var dataColumns: [(label: SKLabelNode, speed: CGFloat)] = []
    private let frenzyOverlay: SKSpriteNode
    private let empOverlay: SKSpriteNode

    init(size: CGSize, theme: BackgroundTheme) {
        self.sceneSize = size
        self.theme = theme

        frenzyOverlay = SKSpriteNode(color: UIColor(red: 0.9, green: 0.05, blue: 0.42, alpha: 0.0), size: size)
        frenzyOverlay.position = CGPoint(x: size.width / 2, y: size.height / 2)
        frenzyOverlay.zPosition = 2
        frenzyOverlay.blendMode = .add

        empOverlay = SKSpriteNode(color: UIColor(red: 0.0, green: 0.9, blue: 1.0, alpha: 0.0), size: size)
        empOverlay.position = CGPoint(x: size.width / 2, y: size.height / 2)
        empOverlay.zPosition = 45

        super.init()
        self.zPosition = 0
        buildTheme()
        addChild(frenzyOverlay)
        addChild(empOverlay)
    }

    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func buildTheme() {
        let base = SKSpriteNode(color: UIColor(red: 0.025, green: 0.02, blue: 0.08, alpha: 1.0), size: sceneSize)
        base.position = CGPoint(x: sceneSize.width / 2, y: sceneSize.height / 2)
        addChild(base)

        switch theme {
        case .nightCityGrid:
            buildNightCityGrid()
        case .dataRain:
            buildDataRain()
        case .pulseNebula:
            buildPulseNebula()
        }

        // 通用轻微 CRT 扫描线
        let scan = SKSpriteNode(texture: ProceduralTextures.scanlineOverlay(size: sceneSize), size: sceneSize)
        scan.position = CGPoint(x: sceneSize.width / 2, y: sceneSize.height / 2)
        scan.alpha = theme == .nightCityGrid ? 0.55 : 0.30
        scan.zPosition = 3
        addChild(scan)
    }

    private func buildNightCityGrid() {
        // 城市剪影
        let cityHeight = sceneSize.height * 0.28
        let city = SKSpriteNode(
            texture: ProceduralTextures.citySilhouette(width: sceneSize.width, height: cityHeight),
            size: CGSize(width: sceneSize.width, height: cityHeight)
        )
        city.position = CGPoint(x: sceneSize.width / 2, y: sceneSize.height * 0.72)
        city.alpha = 0.62
        city.zPosition = 1
        addChild(city)

        // 透视网格
        let gridContainer = SKNode()
        gridContainer.zPosition = 1
        let horizonY = sceneSize.height * 0.62
        let vanishX = sceneSize.width * 0.5

        let path = CGMutablePath()
        for i in -8...8 {
            let bottomX = vanishX + CGFloat(i) * (sceneSize.width * 0.14)
            path.move(to: CGPoint(x: vanishX + CGFloat(i) * 14, y: horizonY))
            path.addLine(to: CGPoint(x: bottomX, y: 0))
        }
        let vLines = SKShapeNode(path: path)
        vLines.strokeColor = UIColor(red: 0.0, green: 0.85, blue: 1.0, alpha: 0.22)
        vLines.lineWidth = 1.0
        gridContainer.addChild(vLines)

        let hNode = SKNode()
        gridContainer.addChild(hNode)
        self.gridLinesNode = hNode
        addChild(gridContainer)
    }

    private func buildDataRain() {
        let glyphs = ["0", "1", "A", "F", "X", "9", "7", "C", "Z", "3"]
        let colCount = 16
        let colW = sceneSize.width / CGFloat(colCount)

        for col in 0..<colCount {
            var str = ""
            for row in 0..<18 {
                str += glyphs[(col * 7 + row * 3) % glyphs.count]
                if row < 17 { str += "\n" }
            }
            let label = SKLabelNode(text: str)
            label.numberOfLines = 18
            label.fontName = "Menlo-Bold"
            label.fontSize = 11
            label.fontColor = UIColor(red: 0.12, green: 1.0, blue: 0.42, alpha: CGFloat.random(in: 0.16...0.36))
            label.position = CGPoint(
                x: colW * (CGFloat(col) + 0.5),
                y: CGFloat.random(in: 0...sceneSize.height)
            )
            label.zPosition = 1
            addChild(label)
            dataColumns.append((label: label, speed: CGFloat.random(in: 55...125)))
        }
    }

    private func buildPulseNebula() {
        let glow1 = SKSpriteNode(
            texture: ProceduralTextures.radialGlow(color: UIColor(red: 0.55, green: 0.18, blue: 0.95, alpha: 1.0), size: 128),
            size: CGSize(width: sceneSize.width * 1.1, height: sceneSize.width * 1.1)
        )
        glow1.position = CGPoint(x: sceneSize.width * 0.48, y: sceneSize.height * 0.58)
        glow1.alpha = 0.24
        glow1.blendMode = .add
        glow1.zPosition = 1
        addChild(glow1)

        let glow2 = SKSpriteNode(
            texture: ProceduralTextures.radialGlow(color: UIColor(red: 0.0, green: 0.9, blue: 1.0, alpha: 1.0), size: 128),
            size: CGSize(width: sceneSize.width * 0.85, height: sceneSize.width * 0.85)
        )
        glow2.position = CGPoint(x: sceneSize.width * 0.5, y: sceneSize.height * 0.34)
        glow2.alpha = 0.18
        glow2.blendMode = .add
        glow2.zPosition = 1
        addChild(glow2)
    }

    func emitImpactRipple(at point: CGPoint, color: UIColor) {
        guard theme == .pulseNebula else { return }
        let ring = SKShapeNode(circleOfRadius: 16)
        ring.position = point
        ring.strokeColor = color.withAlphaComponent(0.55)
        ring.fillColor = .clear
        ring.lineWidth = 2.0
        ring.zPosition = 1
        addChild(ring)

        let anim = SKAction.group([
            SKAction.scale(to: 9.0, duration: 0.85),
            SKAction.fadeOut(withDuration: 0.85)
        ])
        ring.run(SKAction.sequence([anim, SKAction.removeFromParent()]))
    }

    func setOverdriveFrenzy(_ active: Bool) {
        frenzyOverlay.removeAllActions()
        if active {
            let pulse = SKAction.sequence([
                SKAction.fadeAlpha(to: 0.22, duration: 0.35),
                SKAction.fadeAlpha(to: 0.08, duration: 0.35)
            ])
            frenzyOverlay.run(SKAction.repeatForever(pulse))
        } else {
            frenzyOverlay.run(SKAction.fadeAlpha(to: 0.0, duration: 0.3))
        }
    }

    func triggerEMPFlash() {
        empOverlay.removeAllActions()
        let flash = SKAction.sequence([
            SKAction.fadeAlpha(to: 0.45, duration: 0.05),
            SKAction.fadeAlpha(to: 0.05, duration: 0.06),
            SKAction.fadeAlpha(to: 0.38, duration: 0.05),
            SKAction.fadeAlpha(to: 0.0, duration: 0.25)
        ])
        empOverlay.run(flash)

        // 生成随机故障像素块
        for _ in 0..<12 {
            let w = CGFloat.random(in: 35...120)
            let h = CGFloat.random(in: 6...22)
            let bar = SKSpriteNode(
                color: Bool.random() ? UIColor.cyan.withAlphaComponent(0.6) : UIColor.magenta.withAlphaComponent(0.6),
                size: CGSize(width: w, height: h)
            )
            bar.position = CGPoint(
                x: CGFloat.random(in: 40...(sceneSize.width - 40)),
                y: CGFloat.random(in: 80...(sceneSize.height - 60))
            )
            bar.zPosition = 46
            addChild(bar)
            bar.run(SKAction.sequence([
                SKAction.wait(forDuration: Double.random(in: 0.08...0.24)),
                SKAction.removeFromParent()
            ]))
        }
    }

    func update(dt: TimeInterval) {
        switch theme {
        case .nightCityGrid:
            guard let hNode = gridLinesNode else { return }
            gridScrollPhase = (gridScrollPhase + CGFloat(dt) * 0.48).truncatingRemainder(dividingBy: 1.0)
            hNode.removeAllChildren()
            let horizonY = sceneSize.height * 0.62
            let path = CGMutablePath()
            for i in 0..<9 {
                let raw = (CGFloat(i) / 9.0 + gridScrollPhase / 9.0)
                let depth = pow(raw, 1.8)
                let y = horizonY * (1.0 - depth)
                path.move(to: CGPoint(x: 0, y: y))
                path.addLine(to: CGPoint(x: sceneSize.width, y: y))
            }
            let shape = SKShapeNode(path: path)
            shape.strokeColor = UIColor(red: 1.0, green: 0.16, blue: 0.68, alpha: 0.25)
            shape.lineWidth = 1.0
            hNode.addChild(shape)

        case .dataRain:
            for item in dataColumns {
                item.label.position.y -= item.speed * CGFloat(dt)
                if item.label.position.y < -120 {
                    item.label.position.y = sceneSize.height + 120
                }
            }

        case .pulseNebula:
            break
        }
    }
}
