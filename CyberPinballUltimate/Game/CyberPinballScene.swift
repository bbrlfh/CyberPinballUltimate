import SpriteKit
import CoreMotion
import SwiftUI

/// 赛博朋克弹珠台核心物理与玩法引擎
final class CyberPinballScene: SKScene, SKPhysicsContactDelegate {

    // MARK: - 外部回调与配置
    let mode: GameMode
    let skin: BallSkin
    let theme: BackgroundTheme
    let initialBallSaveDuration: TimeInterval
    let overdriveChargeMultiplier: Double
    var onHUDUpdate: ((PinballHUDState) -> Void)?
    var onGameOver: ((Int, Int) -> Void)?
    var onAchievementUnlock: ((AchievementID) -> Void)?
    var onPortalWarpRecorded: (() -> Void)?

    // MARK: - 场景尺寸与常量
    static let logicalSize = CGSize(width: 420, height: 780)
    private let centerX: CGFloat = 193
    private let plungerX: CGFloat = 385
    private let plungerRestY: CGFloat = 76

    // MARK: - 节点引用
    private let worldNode = SKNode()
    private var backgroundLayer: CyberBackgroundLayer!
    private var leftFlipper: CyberFlipperNode!
    private var rightFlipper: CyberFlipperNode!
    private var bumpers: [CyberBumperNode] = []
    private var dropTargets: [CyberDropTargetNode] = []
    private var cybLanes: [CYBLaneNode] = []
    private var spinner: CyberSpinnerNode!
    private var portalIn: QuantumPortalNode!
    private var portalOut: QuantumPortalNode!
    private var kickback: KickbackNode!
    private var ballSaveLaserNode: SKShapeNode!
    private var plungerRodNode: SKShapeNode!
    private var oneWayGateNode: SKShapeNode!
    private var tiltRedOverlay: SKSpriteNode!
    private var bossNode: BossHologramNode?

    private var activeBalls: [CyberBallNode] = []
    private var orbitDirections: [ObjectIdentifier: CGVector] = [:]
    private var slingshotNormals: [ObjectIdentifier: CGVector] = [:]

    // MARK: - 游戏状态
    private var hud = PinballHUDState()
    private var lastUpdateTime: TimeInterval = 0
    private var lastHUDPushTime: TimeInterval = 0
    private var bumperComboCount: Int = 0
    private var lastHitTime: TimeInterval = 0
    private var lastNudgeTime: TimeInterval = 0
    private var nudgeDecayTimer: TimeInterval = 0
    private var isPlungerCharging: Bool = false
    private var plungerChargeAmount: CGFloat = 0
    private var isGameFinished: Bool = false
    private var isScenePaused: Bool = false
    private var stallTimers: [ObjectIdentifier: TimeInterval] = [:]

    // MARK: - CoreMotion 晃台检测
    private let motionManager = CMMotionManager()
    private var lastMotionNudgeTime: TimeInterval = 0
    private var soundEnabled: Bool = true
    private var hapticsEnabled: Bool = true
    private var motionNudgeEnabled: Bool = true

    // MARK: - 初始化
    init(
        mode: GameMode,
        skin: BallSkin,
        theme: BackgroundTheme,
        ballSaveDuration: TimeInterval,
        overdriveChargeMultiplier: Double,
        soundEnabled: Bool,
        hapticsEnabled: Bool,
        motionNudgeEnabled: Bool
    ) {
        self.mode = mode
        self.skin = skin
        self.theme = theme
        self.initialBallSaveDuration = ballSaveDuration
        self.overdriveChargeMultiplier = overdriveChargeMultiplier
        self.soundEnabled = soundEnabled
        self.hapticsEnabled = hapticsEnabled
        self.motionNudgeEnabled = motionNudgeEnabled
        super.init(size: Self.logicalSize)
        self.scaleMode = .aspectFit
    }

    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        motionManager.stopDeviceMotionUpdates()
    }

    // MARK: - 生命周期
    override func didMove(to view: SKView) {
        view.isMultipleTouchEnabled = true
        backgroundColor = UIColor(red: 0.02, green: 0.015, blue: 0.07, alpha: 1.0)

        physicsWorld.gravity = CGVector(dx: 0, dy: -6.8)
        physicsWorld.contactDelegate = self

        addChild(worldNode)
        buildBackground()
        buildTableGeometry()
        buildCoreDevices()
        buildBossIfNeeded()
        buildTiltOverlay()

        resetRunState()
        spawnBallInLauncher()
        startCoreMotionIfNeeded()
        pushHUD(force: true)
    }

    func updateSettings(sound: Bool, haptics: Bool, motionNudge: Bool) {
        self.soundEnabled = sound
        self.hapticsEnabled = haptics
        self.motionNudgeEnabled = motionNudge
        SynthSoundManager.shared.isSoundEnabled = sound
        if motionNudge {
            startCoreMotionIfNeeded()
        } else {
            motionManager.stopDeviceMotionUpdates()
        }
    }

    func setGamePaused(_ paused: Bool) {
        isScenePaused = paused
        self.isPaused = paused
    }

    func stopMotionUpdates() {
        motionManager.stopDeviceMotionUpdates()
    }

    // MARK: - 构建背景与物理台面
    private func buildBackground() {
        backgroundLayer = CyberBackgroundLayer(size: size, theme: theme)
        worldNode.addChild(backgroundLayer)
    }

    private func buildTableGeometry() {
        // 1. 外框与顶部半圆弧轨道 (Hyper-Orbit 外壁)
        let outerPath = CGMutablePath()
        outerPath.move(to: CGPoint(x: 18, y: 20))
        outerPath.addLine(to: CGPoint(x: 18, y: 555))
        outerPath.addArc(center: CGPoint(x: 210, y: 555), radius: 192, startAngle: .pi, endAngle: 0, clockwise: true)
        outerPath.addLine(to: CGPoint(x: 402, y: 20))
        addWallNode(path: outerPath, color: UIColor(red: 0.0, green: 0.9, blue: 1.0, alpha: 0.85), width: 3.5)

        // 2. 发球道隔离墙
        let plungerDivider = CGMutablePath()
        plungerDivider.move(to: CGPoint(x: 368, y: 20))
        plungerDivider.addLine(to: CGPoint(x: 368, y: 582))
        addWallNode(path: plungerDivider, color: UIColor(red: 0.0, green: 0.78, blue: 1.0, alpha: 0.75), width: 3.0, category: PhysicsCategory.plungerWall)

        // 发球道顶部单向门（防止主台面弹珠掉回发球道）
        let gatePath = CGMutablePath()
        gatePath.move(to: CGPoint(x: 368, y: 582))
        gatePath.addLine(to: CGPoint(x: 402, y: 615))
        oneWayGateNode = SKShapeNode(path: gatePath)
        oneWayGateNode.strokeColor = UIColor(red: 1.0, green: 0.8, blue: 0.2, alpha: 0.55)
        oneWayGateNode.lineWidth = 2.5
        oneWayGateNode.zPosition = 8
        let gateBody = SKPhysicsBody(edgeFrom: CGPoint(x: 368, y: 582), to: CGPoint(x: 402, y: 615))
        gateBody.isDynamic = false
        gateBody.categoryBitMask = PhysicsCategory.oneWayGate
        gateBody.collisionBitMask = PhysicsCategory.none
        gateBody.contactTestBitMask = PhysicsCategory.ball
        oneWayGateNode.physicsBody = gateBody
        worldNode.addChild(oneWayGateNode)

        // 发球器推杆底座
        let springPath = CGMutablePath()
        springPath.move(to: CGPoint(x: 372, y: 54))
        springPath.addLine(to: CGPoint(x: 398, y: 54))
        plungerRodNode = SKShapeNode(path: springPath)
        plungerRodNode.strokeColor = UIColor(red: 1.0, green: 0.25, blue: 0.65, alpha: 0.95)
        plungerRodNode.lineWidth = 5.0
        plungerRodNode.glowWidth = 4.0
        plungerRodNode.zPosition = 12
        let plungerFloor = SKPhysicsBody(edgeFrom: CGPoint(x: 368, y: 52), to: CGPoint(x: 402, y: 52))
        plungerFloor.isDynamic = false
        plungerFloor.restitution = 0.2
        plungerFloor.categoryBitMask = PhysicsCategory.wall
        plungerRodNode.physicsBody = plungerFloor
        worldNode.addChild(plungerRodNode)

        // 3. 外圈光速轨道 (Hyper-Orbit 内弧导轨)
        let innerOrbitPath = CGMutablePath()
        innerOrbitPath.addArc(
            center: CGPoint(x: centerX, y: 555),
            radius: 134,
            startAngle: .pi * 0.92,
            endAngle: .pi * 0.08,
            clockwise: true
        )
        addWallNode(path: innerOrbitPath, color: UIColor(red: 1.0, green: 0.16, blue: 0.72, alpha: 0.85), width: 3.0)

        // Hyper-Orbit 加速感应区（左上与右上弧段）
        addOrbitBoostSensor(at: CGPoint(x: 82, y: 678), direction: CGVector(dx: 1, dy: 0.68), name: "orbitLeft")
        addOrbitBoostSensor(at: CGPoint(x: 308, y: 678), direction: CGVector(dx: 1, dy: -0.68), name: "orbitRight")

        // 4. 顶部 C-Y-B 通道隔板
        for dividerX in [170.5, 215.5] as [CGFloat] {
            let p = CGMutablePath()
            p.move(to: CGPoint(x: dividerX, y: 618))
            p.addLine(to: CGPoint(x: dividerX, y: 662))
            addWallNode(path: p, color: UIColor(red: 0.0, green: 0.9, blue: 1.0, alpha: 0.75), width: 3.0)
        }

        // 5. 侧边 Drop Target 背面防护栏
        let dtBack = CGMutablePath()
        dtBack.move(to: CGPoint(x: 30, y: 336))
        dtBack.addLine(to: CGPoint(x: 30, y: 215))
        addWallNode(path: dtBack, color: UIColor(red: 0.15, green: 1.0, blue: 0.45, alpha: 0.45), width: 2.5)

        // 6. 霓虹风车斜向窄通道 (Spinner Lane: 右中斜通道)
        let spinnerInnerWall = CGMutablePath()
        spinnerInnerWall.move(to: CGPoint(x: 318, y: 292))
        spinnerInnerWall.addLine(to: CGPoint(x: 332, y: 392))
        addWallNode(path: spinnerInnerWall, color: UIColor(red: 1.0, green: 0.82, blue: 0.18, alpha: 0.85), width: 3.0)

        // 7. 真实底部内外侧道 (Inlanes & Outlanes)
        // 左侧内侧道导轨 (58, 205 -> 58, 136 -> 117, 100)
        let leftInlane = CGMutablePath()
        leftInlane.move(to: CGPoint(x: 58, y: 205))
        leftInlane.addLine(to: CGPoint(x: 58, y: 136))
        leftInlane.addLine(to: CGPoint(x: 117, y: 100))
        addWallNode(path: leftInlane, color: UIColor(red: 0.0, green: 0.95, blue: 1.0, alpha: 0.9), width: 3.2)

        // 右侧内侧道导轨 (328, 205 -> 328, 136 -> 269, 100)
        let rightInlane = CGMutablePath()
        rightInlane.move(to: CGPoint(x: 328, y: 205))
        rightInlane.addLine(to: CGPoint(x: 328, y: 136))
        rightInlane.addLine(to: CGPoint(x: 269, y: 100))
        addWallNode(path: rightInlane, color: UIColor(red: 1.0, green: 0.2, blue: 0.72, alpha: 0.9), width: 3.2)

        // 底部外侧导流斜坡 (引导出界球进入底部 Drain)
        let leftDrainSlope = CGMutablePath()
        leftDrainSlope.move(to: CGPoint(x: 18, y: 108))
        leftDrainSlope.addLine(to: CGPoint(x: 118, y: 36))
        addWallNode(path: leftDrainSlope, color: UIColor(red: 0.4, green: 0.45, blue: 0.75, alpha: 0.8), width: 3.0)

        let rightDrainSlope = CGMutablePath()
        rightDrainSlope.move(to: CGPoint(x: 368, y: 108))
        rightDrainSlope.addLine(to: CGPoint(x: 268, y: 36))
        addWallNode(path: rightDrainSlope, color: UIColor(red: 0.4, green: 0.45, blue: 0.75, alpha: 0.8), width: 3.0)

        // 8. 底部左右对称三角弹射板 (Slingshots，留足 30pt+ 内侧通道宽度防卡球)
        addSlingshot(
            points: [CGPoint(x: 90, y: 204), CGPoint(x: 90, y: 152), CGPoint(x: 130, y: 130)],
            kickNormal: CGVector(dx: 0.82, dy: 0.57),
            color: UIColor(red: 0.0, green: 0.95, blue: 1.0, alpha: 1.0)
        )
        addSlingshot(
            points: [CGPoint(x: 296, y: 204), CGPoint(x: 296, y: 152), CGPoint(x: 256, y: 130)],
            kickNormal: CGVector(dx: -0.82, dy: 0.57),
            color: UIColor(red: 1.0, green: 0.2, blue: 0.72, alpha: 1.0)
        )

        // 9. 底部 Drain 掉落检测区
        let drainNode = SKNode()
        drainNode.name = "drain"
        drainNode.position = CGPoint(x: centerX, y: 12)
        let drainBody = SKPhysicsBody(rectangleOf: CGSize(width: 240, height: 22))
        drainBody.isDynamic = false
        drainBody.categoryBitMask = PhysicsCategory.drain
        drainBody.collisionBitMask = PhysicsCategory.none
        drainBody.contactTestBitMask = PhysicsCategory.ball
        drainNode.physicsBody = drainBody
        worldNode.addChild(drainNode)
    }

    private func addWallNode(
        path: CGPath,
        color: UIColor,
        width: CGFloat,
        category: UInt32 = PhysicsCategory.wall
    ) {
        let shape = SKShapeNode(path: path)
        shape.strokeColor = color
        shape.lineWidth = width
        shape.glowWidth = 2.5
        shape.lineCap = .round
        shape.lineJoin = .round
        shape.zPosition = 8

        let body = SKPhysicsBody(edgeChainFrom: path)
        body.isDynamic = false
        body.restitution = 0.42
        body.friction = 0.03
        body.categoryBitMask = category
        body.collisionBitMask = PhysicsCategory.ball
        shape.physicsBody = body
        worldNode.addChild(shape)
    }

    private func addOrbitBoostSensor(at point: CGPoint, direction: CGVector, name: String) {
        let ring = SKShapeNode(circleOfRadius: 16)
        ring.position = point
        ring.strokeColor = UIColor(red: 0.0, green: 1.0, blue: 0.92, alpha: 0.55)
        ring.fillColor = UIColor(red: 0.0, green: 1.0, blue: 0.92, alpha: 0.12)
        ring.lineWidth = 1.5
        ring.glowWidth = 3.0
        ring.zPosition = 7
        ring.name = name

        let body = SKPhysicsBody(circleOfRadius: 18)
        body.isDynamic = false
        body.categoryBitMask = PhysicsCategory.orbitBoost
        body.collisionBitMask = PhysicsCategory.none
        body.contactTestBitMask = PhysicsCategory.ball
        ring.physicsBody = body
        orbitDirections[ObjectIdentifier(ring)] = direction
        worldNode.addChild(ring)

        // 指示箭头动画
        ring.run(SKAction.repeatForever(SKAction.sequence([
            SKAction.fadeAlpha(to: 0.95, duration: 0.45),
            SKAction.fadeAlpha(to: 0.35, duration: 0.45)
        ])))
    }

    private func addSlingshot(points: [CGPoint], kickNormal: CGVector, color: UIColor) {
        let path = CGMutablePath()
        path.addLines(between: points)
        path.closeSubpath()

        let shape = SKShapeNode(path: path)
        shape.fillColor = color.withAlphaComponent(0.16)
        shape.strokeColor = color
        shape.lineWidth = 2.6
        shape.glowWidth = 3.5
        shape.zPosition = 11
        shape.name = "slingshot"
        slingshotNormals[ObjectIdentifier(shape)] = kickNormal

        let body = SKPhysicsBody(polygonFrom: path)
        body.isDynamic = false
        body.restitution = 1.1
        body.categoryBitMask = PhysicsCategory.slingshot
        body.collisionBitMask = PhysicsCategory.ball
        body.contactTestBitMask = PhysicsCategory.ball
        shape.physicsBody = body
        worldNode.addChild(shape)
    }

    private func buildCoreDevices() {
        // 1. 左右能量挡板
        leftFlipper = CyberFlipperNode(isLeft: true, length: 62)
        leftFlipper.position = CGPoint(x: 119, y: 98)
        worldNode.addChild(leftFlipper)

        rightFlipper = CyberFlipperNode(isLeft: false, length: 62)
        rightFlipper.position = CGPoint(x: 267, y: 98)
        worldNode.addChild(rightFlipper)

        // 2. 3 个高弹性核心反应堆 Bumpers
        let bumperPositions = [
            CGPoint(x: 138, y: 472),
            CGPoint(x: 248, y: 472),
            CGPoint(x: centerX, y: 404)
        ]
        for (idx, pos) in bumperPositions.enumerated() {
            let bumper = CyberBumperNode(radius: 22, initialColorIndex: idx)
            bumper.position = pos
            worldNode.addChild(bumper)
            bumpers.append(bumper)
        }

        // 3. 顶部 C / Y / B 通道灯
        let cybLetters = ["C", "Y", "B"]
        let cybXs: [CGFloat] = [148, 193, 238]
        for (i, letter) in cybLetters.enumerated() {
            let lane = CYBLaneNode(letter: letter)
            lane.position = CGPoint(x: cybXs[i], y: 642)
            worldNode.addChild(lane)
            cybLanes.append(lane)
        }

        // 4. 侧边 3 个可击倒骇客靶板 (Drop Targets)
        let targetYs: [CGFloat] = [312, 274, 236]
        for (i, ty) in targetYs.enumerated() {
            let dt = CyberDropTargetNode(index: i)
            dt.position = CGPoint(x: 45, y: ty)
            worldNode.addChild(dt)
            dropTargets.append(dt)
        }

        // 5. 霓虹风车通道 Spinner
        spinner = CyberSpinnerNode(width: 34)
        spinner.position = CGPoint(x: 346, y: 346)
        spinner.zRotation = -0.14
        spinner.onHalfRevolution = { [weak self] in
            guard let self else { return }
            self.addScore(base: 120)
            SynthSoundManager.shared.playSpinnerTick(speedFactor: Double.random(in: 0.95...1.45))
        }
        worldNode.addChild(spinner)

        // 6. 量子虫洞传送门（中左入口 -> 右上出口）
        portalIn = QuantumPortalNode(isEntrance: true)
        portalIn.position = CGPoint(x: 78, y: 388)
        worldNode.addChild(portalIn)

        portalOut = QuantumPortalNode(isEntrance: false)
        portalOut.position = CGPoint(x: 306, y: 516)
        worldNode.addChild(portalOut)

        // 7. 左侧外道激光反推器 Kickback
        kickback = KickbackNode(width: 26)
        kickback.position = CGPoint(x: 38, y: 126)
        worldNode.addChild(kickback)

        // 8. 开局激光救球护盾 (Ball Save Gate，完整覆盖底部掉落口)
        let bsPath = CGMutablePath()
        bsPath.move(to: CGPoint(x: 108, y: 44))
        bsPath.addLine(to: CGPoint(x: 278, y: 44))
        ballSaveLaserNode = SKShapeNode(path: bsPath)
        ballSaveLaserNode.strokeColor = UIColor(red: 0.15, green: 1.0, blue: 0.65, alpha: 0.9)
        ballSaveLaserNode.lineWidth = 4.0
        ballSaveLaserNode.glowWidth = 6.0
        ballSaveLaserNode.zPosition = 13
        let bsBody = SKPhysicsBody(edgeFrom: CGPoint(x: 108, y: 44), to: CGPoint(x: 278, y: 44))
        bsBody.isDynamic = false
        bsBody.categoryBitMask = PhysicsCategory.ballSave
        bsBody.collisionBitMask = PhysicsCategory.none
        bsBody.contactTestBitMask = PhysicsCategory.ball
        ballSaveLaserNode.physicsBody = bsBody
        worldNode.addChild(ballSaveLaserNode)

        // 桌面装饰霓虹文字与标记
        let logo = SKLabelNode(text: "CYBER OVERDRIVE")
        logo.fontName = "Menlo-Bold"
        logo.fontSize = 11
        logo.fontColor = UIColor(red: 0.0, green: 0.9, blue: 1.0, alpha: 0.28)
        logo.position = CGPoint(x: centerX, y: 248)
        logo.zPosition = 4
        worldNode.addChild(logo)

        let orbitLabel = SKLabelNode(text: "HYPER-ORBIT x2")
        orbitLabel.fontName = "Menlo-Bold"
        orbitLabel.fontSize = 9
        orbitLabel.fontColor = UIColor(red: 1.0, green: 0.25, blue: 0.72, alpha: 0.42)
        orbitLabel.position = CGPoint(x: centerX, y: 718)
        orbitLabel.zPosition = 4
        worldNode.addChild(orbitLabel)
    }

    private func buildBossIfNeeded() {
        guard mode == .bossRaid else { return }
        let node = BossHologramNode(stage: hud.bossStage)
        node.position = CGPoint(x: centerX, y: 556)
        worldNode.addChild(node)
        self.bossNode = node
    }

    private func buildTiltOverlay() {
        tiltRedOverlay = SKSpriteNode(color: UIColor(red: 1.0, green: 0.08, blue: 0.12, alpha: 0.0), size: size)
        tiltRedOverlay.position = CGPoint(x: size.width / 2, y: size.height / 2)
        tiltRedOverlay.zPosition = 50
        worldNode.addChild(tiltRedOverlay)
    }

    // MARK: - 初始化与重开
    private func resetRunState() {
        hud = PinballHUDState()
        switch mode {
        case .classic:
            hud.ballsRemaining = 3
        case .timeAttack:
            hud.ballsRemaining = 99
        case .bossRaid:
            hud.ballsRemaining = 5
        }
        hud.timeRemaining = 120.0
        hud.ballSaveTimeRemaining = initialBallSaveDuration
        hud.kickbackCharged = true
        hud.bossStage = 1
        configureBossStats(stage: 1)
        kickback.setCharged(true)
        updateBallSaveVisual()
    }

    private func configureBossStats(stage: Int) {
        let maxShield = 100.0 + Double(stage - 1) * 40.0
        let maxHP = 120.0 + Double(stage - 1) * 70.0
        hud.bossMaxShield = maxShield
        hud.bossShield = maxShield
        hud.bossMaxHP = maxHP
        hud.bossHP = maxHP
        hud.empCountdown = 25.0
        bossNode?.updateShieldVisual(hasShield: true)
    }

    // MARK: - 弹珠生成与发球
    private func spawnBallInLauncher() {
        let ball = CyberBallNode(skin: skin)
        ball.position = CGPoint(x: plungerX, y: plungerRestY)
        worldNode.addChild(ball)
        ball.attachTrail(to: worldNode)
        activeBalls.append(ball)

        hud.activeBallCount = activeBalls.count
        hud.isBallInLauncher = true
        hud.ballSaveTimeRemaining = max(hud.ballSaveTimeRemaining, initialBallSaveDuration)
        hud.isTilted = false
        hud.nudgeWarnings = 0
        leftFlipper.setTiltLocked(false)
        rightFlipper.setTiltLocked(false)
        setTiltOverlay(active: false)
        updateBallSaveVisual()
    }

    private func spawnMultiballExtras() {
        for i in 0..<2 {
            let ball = CyberBallNode(skin: skin)
            ball.position = CGPoint(x: 306 + CGFloat(i) * 14, y: 516)
            worldNode.addChild(ball)
            ball.attachTrail(to: worldNode)
            ball.physicsBody?.velocity = CGVector(
                dx: -240 - CGFloat(i) * 90,
                dy: -160
            )
            activeBalls.append(ball)
        }
        hud.activeBallCount = activeBalls.count
    }

    func setPlungerCharging(_ charging: Bool) {
        guard !isGameFinished, !isScenePaused else { return }
        if charging {
            if isAnyBallInLauncher() {
                isPlungerCharging = true
            }
        } else if isPlungerCharging {
            isPlungerCharging = false
            let power = plungerChargeAmount < 0.18 ? 0.65 : plungerChargeAmount
            launchBallFromPlunger(powerRatio: max(0.45, power))
            plungerChargeAmount = 0
            hud.plungerCharge = 0
            plungerRodNode.position.y = 0
        }
    }

    func quickLaunchPlunger() {
        guard isAnyBallInLauncher() else { return }
        launchBallFromPlunger(powerRatio: 0.92)
    }

    private func isAnyBallInLauncher() -> Bool {
        activeBalls.contains { $0.position.x > 368 && $0.position.y < 140 }
    }

    private func launchBallFromPlunger(powerRatio: CGFloat) {
        var launched = false
        for ball in activeBalls where ball.position.x > 368 && ball.position.y < 145 {
            let speed = 1280.0 + powerRatio * 520.0
            ball.physicsBody?.velocity = CGVector(dx: 0, dy: speed)
            launched = true
        }
        if launched {
            hud.isBallInLauncher = false
            SynthSoundManager.shared.play(.plungerLaunch)
            HapticsManager.impact(.medium, enabled: hapticsEnabled)
        }
    }

    // MARK: - 挡板与晃台输入控制
    func setLeftFlipper(_ pressed: Bool) {
        let wasPressed = leftFlipper.isPressed
        leftFlipper.setPressed(pressed, tilted: hud.isTilted)
        if pressed && !wasPressed && !hud.isTilted {
            SynthSoundManager.shared.play(.flipperUp, volume: 0.7)
            HapticsManager.impact(.light, enabled: hapticsEnabled)
            cycleCYBLanes(shiftRight: false)
        } else if !pressed && wasPressed {
            SynthSoundManager.shared.play(.flipperDown, volume: 0.45)
        }
    }

    func setRightFlipper(_ pressed: Bool) {
        let wasPressed = rightFlipper.isPressed
        rightFlipper.setPressed(pressed, tilted: hud.isTilted)
        if pressed && !wasPressed && !hud.isTilted {
            SynthSoundManager.shared.play(.flipperUp, volume: 0.7)
            HapticsManager.impact(.light, enabled: hapticsEnabled)
            cycleCYBLanes(shiftRight: true)
        } else if !pressed && wasPressed {
            SynthSoundManager.shared.play(.flipperDown, volume: 0.45)
        }
    }

    private func cycleCYBLanes(shiftRight: Bool) {
        let states = cybLanes.map { $0.isLit }
        guard states.contains(true) && states.contains(false) else { return }
        if shiftRight {
            cybLanes[0].setLit(states[2])
            cybLanes[1].setLit(states[0])
            cybLanes[2].setLit(states[1])
        } else {
            cybLanes[0].setLit(states[1])
            cybLanes[1].setLit(states[2])
            cybLanes[2].setLit(states[0])
        }
    }

    func triggerNudge(directionX: CGFloat) {
        guard !isGameFinished, !isScenePaused, !hud.isTilted else { return }
        let now = CACurrentMediaTime()
        guard now - lastNudgeTime > 0.25 else { return }
        lastNudgeTime = now
        nudgeDecayTimer = 7.5

        // 对非发球道内的弹珠施加横向轻推
        for ball in activeBalls where ball.position.x < 366 && !ball.isCapturedInPortal {
            ball.physicsBody?.applyImpulse(CGVector(dx: directionX * 14.0, dy: 6.5))
        }

        // 台面微震动画
        let shake = SKAction.sequence([
            SKAction.moveBy(x: directionX * 6, y: 2, duration: 0.04),
            SKAction.moveTo(x: 0, duration: 0.08)
        ])
        worldNode.run(shake)
        worldNode.position.y = 0

        hud.nudgeWarnings += 1
        if hud.nudgeWarnings >= 3 {
            activateTiltLock()
        } else {
            SynthSoundManager.shared.play(.nudgeWarning)
            HapticsManager.impact(.rigid, enabled: hapticsEnabled)
            showBanner("NUDGE WARNING \(hud.nudgeWarnings)/3", subtext: "小心触发 TILT 锁定", color: .orange)
        }
        pushHUD(force: true)
    }

    private func activateTiltLock() {
        hud.isTilted = true
        leftFlipper.setTiltLocked(true)
        rightFlipper.setTiltLocked(true)
        setTiltOverlay(active: true)
        SynthSoundManager.shared.play(.tiltBuzz)
        HapticsManager.notify(.error, enabled: hapticsEnabled)
        showBanner("TILT!", subtext: "挡板已锁定直至本球结束", color: .red)
    }

    private func setTiltOverlay(active: Bool) {
        tiltRedOverlay.removeAllActions()
        if active {
            let pulse = SKAction.sequence([
                SKAction.fadeAlpha(to: 0.28, duration: 0.25),
                SKAction.fadeAlpha(to: 0.14, duration: 0.25)
            ])
            tiltRedOverlay.run(SKAction.repeatForever(pulse))
        } else {
            tiltRedOverlay.run(SKAction.fadeAlpha(to: 0.0, duration: 0.2))
        }
    }

    // MARK: - CoreMotion 加速度计
    private func startCoreMotionIfNeeded() {
        guard motionNudgeEnabled, motionManager.isDeviceMotionAvailable else { return }
        motionManager.deviceMotionUpdateInterval = 1.0 / 30.0
        motionManager.startDeviceMotionUpdates(to: .main) { [weak self] data, _ in
            guard let data else { return }
            let ax = data.userAcceleration.x
            let ay = data.userAcceleration.y
            Task { @MainActor [weak self] in
                guard let self else { return }
                let now = CACurrentMediaTime()
                if (abs(ax) > 0.78 || abs(ay) > 0.85) && (now - self.lastMotionNudgeTime > 0.45) {
                    self.lastMotionNudgeTime = now
                    let dir: CGFloat = ax >= 0 ? 1.0 : -1.0
                    self.triggerNudge(directionX: dir)
                }
            }
        }
    }

    // MARK: - 帧更新循环
    override func update(_ currentTime: TimeInterval) {
        guard !isGameFinished else { return }
        if lastUpdateTime == 0 { lastUpdateTime = currentTime }
        let dt = min(0.05, max(0.0, currentTime - lastUpdateTime))
        lastUpdateTime = currentTime

        backgroundLayer.update(dt: dt)
        spinner.update(dt: dt)

        // 发球蓄力
        if isPlungerCharging {
            plungerChargeAmount = min(1.0, plungerChargeAmount + CGFloat(dt) * 1.15)
            hud.plungerCharge = Double(plungerChargeAmount)
            plungerRodNode.position.y = -plungerChargeAmount * 22.0
        }

        // 发球道单向门动态控制
        updateOneWayGate()

        // 激光救球倒计时
        if hud.ballSaveTimeRemaining > 0 && !hud.isBallInLauncher {
            hud.ballSaveTimeRemaining = max(0, hud.ballSaveTimeRemaining - dt)
            updateBallSaveVisual()
        }

        // 晃台警告冷却衰减
        if hud.nudgeWarnings > 0 && !hud.isTilted {
            nudgeDecayTimer -= dt
            if nudgeDecayTimer <= 0 {
                hud.nudgeWarnings = max(0, hud.nudgeWarnings - 1)
                nudgeDecayTimer = 7.5
            }
        }

        // 连击超时重置 (4.5秒无撞击)
        if hud.comboCount > 0 && currentTime - lastHitTime > 4.5 {
            hud.comboCount = 0
            bumperComboCount = 0
        }

        // 过载多球模式倒计时
        if hud.isOverdriveActive {
            hud.overdriveTimeRemaining -= dt
            if hud.overdriveTimeRemaining <= 0 {
                endOverdriveMode()
            }
        }

        // 限时模式 120 秒倒计时
        if mode == .timeAttack {
            hud.timeRemaining = max(0, hud.timeRemaining - dt)
            if hud.timeRemaining <= 0 {
                finishGame()
                return
            }
        }

        // Boss 攻坚战 EMP 干扰每 25 秒释放一次
        if mode == .bossRaid {
            hud.empCountdown -= dt
            if hud.empCountdown <= 0 {
                hud.empCountdown = 25.0
                triggerBossEMP()
            }
        }

        // 速度上限与防卡球安全检查
        for ball in activeBalls where !ball.isCapturedInPortal {
            if let body = ball.physicsBody {
                let speed = hypot(body.velocity.dx, body.velocity.dy)
                if speed > 1850 {
                    let scale = 1850 / speed
                    body.velocity = CGVector(dx: body.velocity.dx * scale, dy: body.velocity.dy * scale)
                }
                if ball.position.x < 365 && speed < 14 {
                    let key = ObjectIdentifier(ball)
                    let stalled = (stallTimers[key] ?? 0) + dt
                    stallTimers[key] = stalled
                    if stalled > 2.6 {
                        body.applyImpulse(CGVector(dx: CGFloat.random(in: -8...8), dy: 10))
                        stallTimers[key] = 0
                    }
                } else {
                    stallTimers[ObjectIdentifier(ball)] = 0
                }
            }
        }

        hud.isBallInLauncher = isAnyBallInLauncher()

        if currentTime - lastHUDPushTime >= 0.06 {
            lastHUDPushTime = currentTime
            pushHUD(force: false)
        }
    }

    private func updateOneWayGate() {
        let ballNearTopOfPlunger = activeBalls.contains {
            $0.position.x > 362 && $0.position.y > 540 && (($0.physicsBody?.velocity.dy ?? 0) > 40)
        }
        if ballNearTopOfPlunger {
            oneWayGateNode.physicsBody?.collisionBitMask = PhysicsCategory.none
        } else {
            oneWayGateNode.physicsBody?.collisionBitMask = PhysicsCategory.ball
        }
    }

    private func updateBallSaveVisual() {
        let active = hud.ballSaveTimeRemaining > 0
        ballSaveLaserNode.isHidden = !active
        ballSaveLaserNode.physicsBody?.contactTestBitMask = active ? PhysicsCategory.ball : PhysicsCategory.none
        if active && hud.ballSaveTimeRemaining < 3.0 {
            let blink = Int(hud.ballSaveTimeRemaining * 8) % 2 == 0
            ballSaveLaserNode.alpha = blink ? 1.0 : 0.25
        } else {
            ballSaveLaserNode.alpha = 1.0
        }
    }

    // MARK: - 物理碰撞回调
    func didBegin(_ contact: SKPhysicsContact) {
        let (first, second) = orderBodies(contact.bodyA, contact.bodyB)
        guard first.categoryBitMask == PhysicsCategory.ball,
              let ball = first.node as? CyberBallNode else { return }

        let cat = second.categoryBitMask
        let contactPt = contact.contactPoint

        switch cat {
        case PhysicsCategory.flipper:
            if let flipper = second.node as? CyberFlipperNode {
                handleFlipperHit(flipper: flipper, ball: ball)
            }

        case PhysicsCategory.bumper:
            if let bumper = second.node as? CyberBumperNode {
                handleBumperHit(bumper: bumper, ball: ball, at: contactPt)
            }

        case PhysicsCategory.slingshot:
            if let sling = second.node {
                handleSlingshotHit(sling: sling, ball: ball, at: contactPt)
            }

        case PhysicsCategory.dropTarget:
            if let target = second.node as? CyberDropTargetNode {
                handleDropTargetHit(target: target, at: contactPt)
            }

        case PhysicsCategory.orbitBoost:
            if let sensor = second.node {
                handleOrbitBoost(sensor: sensor, ball: ball)
            }

        case PhysicsCategory.portalIn:
            handlePortalCapture(ball: ball)

        case PhysicsCategory.spinner:
            handleSpinnerPass(ball: ball)

        case PhysicsCategory.cybLane:
            if let lane = second.node as? CYBLaneNode {
                handleCYBLaneHit(lane: lane)
            }

        case PhysicsCategory.kickback:
            handleKickbackHit(ball: ball)

        case PhysicsCategory.ballSave:
            handleBallSaveHit(ball: ball)

        case PhysicsCategory.boss:
            handleBossHit(ball: ball, at: contactPt)

        case PhysicsCategory.drain:
            handleBallDrain(ball: ball)

        default:
            break
        }
    }

    private func orderBodies(_ a: SKPhysicsBody, _ b: SKPhysicsBody) -> (SKPhysicsBody, SKPhysicsBody) {
        return a.categoryBitMask <= b.categoryBitMask ? (a, b) : (b, a)
    }

    // MARK: - 各机关逻辑
    private func handleFlipperHit(flipper: CyberFlipperNode, ball: CyberBallNode) {
        let elapsed = CACurrentMediaTime() - flipper.lastFlipUpTime
        guard flipper.isPressed, elapsed < 0.16, let body = ball.physicsBody else { return }

        // 根据球距挡板转轴的比例计算真实弹珠瞄准角度与力度：近轴打向外侧、中段打向正中、近尖端扫向对侧
        let distFromPivot = hypot(ball.position.x - flipper.position.x, ball.position.y - flipper.position.y)
        let leverRatio = max(0.32, min(1.0, distFromPivot / flipper.length))
        let launchSpeed = 640.0 + leverRatio * 340.0
        let aimX = (leverRatio - 0.58) * 520.0 * (flipper.isLeft ? 1.0 : -1.0)
        let aimY = launchSpeed
        let len = max(1, hypot(aimX, aimY))
        body.velocity = CGVector(dx: (aimX / len) * launchSpeed, dy: (aimY / len) * launchSpeed)
        HapticsManager.impact(.light, enabled: hapticsEnabled)
    }

    private func handleBumperHit(bumper: CyberBumperNode, ball: CyberBallNode, at point: CGPoint) {
        bumper.triggerHit(in: worldNode)
        backgroundLayer.emitImpactRipple(at: point, color: .cyan)

        if let body = ball.physicsBody {
            let dx = ball.position.x - bumper.position.x
            let dy = ball.position.y - bumper.position.y
            let len = max(1, hypot(dx, dy))
            body.velocity = CGVector(dx: (dx / len) * 560, dy: (dy / len) * 560)
        }

        bumperComboCount += 1
        addScore(base: 250)
        chargeOverdrive(by: 5.5)
        damageBossShield(by: 8)
        SynthSoundManager.shared.playBumperHit(comboStep: bumperComboCount - 1)
        HapticsManager.impact(.medium, enabled: hapticsEnabled)
    }

    private func handleSlingshotHit(sling: SKNode, ball: CyberBallNode, at point: CGPoint) {
        if let n = slingshotNormals[ObjectIdentifier(sling)], let body = ball.physicsBody {
            body.velocity = CGVector(dx: n.dx * 540, dy: n.dy * 540)
        }
        sling.run(SKAction.sequence([
            SKAction.scale(to: 1.09, duration: 0.05),
            SKAction.scale(to: 1.0, duration: 0.08)
        ]))
        backgroundLayer.emitImpactRipple(at: point, color: .magenta)
        addScore(base: 140)
        chargeOverdrive(by: 3.0)
        SynthSoundManager.shared.play(.slingshot)
        HapticsManager.impact(.light, enabled: hapticsEnabled)
    }

    private func handleDropTargetHit(target: CyberDropTargetNode, at point: CGPoint) {
        guard !target.isDown else { return }
        target.knockDown()
        backgroundLayer.emitImpactRipple(at: point, color: .green)
        addScore(base: 400)
        chargeOverdrive(by: 12.0)
        damageBossShield(by: 18)

        let allDown = dropTargets.allSatisfy { $0.isDown }
        if allDown {
            addScore(base: 1800)
            chargeOverdrive(by: 22.0)
            damageBossShield(by: 34)
            hud.kickbackCharged = true
            kickback.setCharged(true)
            SynthSoundManager.shared.play(.dropTargetClear)
            HapticsManager.notify(.success, enabled: hapticsEnabled)
            showBanner("TARGETS HACKED!", subtext: "过载充能 & KICKBACK 已激活", color: .green)

            run(SKAction.sequence([
                SKAction.wait(forDuration: 0.9),
                SKAction.run { [weak self] in
                    self?.dropTargets.forEach { $0.resetUp() }
                }
            ]))
        } else {
            SynthSoundManager.shared.play(.dropTarget)
            HapticsManager.impact(.medium, enabled: hapticsEnabled)
        }
    }

    private func handleOrbitBoost(sensor: SKNode, ball: CyberBallNode) {
        let now = CACurrentMediaTime()
        guard now - ball.lastOrbitBoostTime > 0.65 else { return }
        ball.lastOrbitBoostTime = now

        if let body = ball.physicsBody {
            let dir: CGFloat = body.velocity.dx >= 0 ? 1.0 : -1.0
            let vec = orbitDirections[ObjectIdentifier(sensor)] ?? CGVector(dx: 1, dy: 0)
            body.velocity = CGVector(dx: dir * abs(vec.dx) * 820, dy: dir * vec.dy * 820)
        }

        addScore(base: 900 * 2)
        chargeOverdrive(by: 14.0)
        damageBossShield(by: 22)
        SynthSoundManager.shared.play(.orbitBoost)
        HapticsManager.impact(.heavy, enabled: hapticsEnabled)
        showBanner("ORBIT x2", subtext: "光速轨道加速得分", color: .cyan)
    }

    private func handlePortalCapture(ball: CyberBallNode) {
        guard !ball.isCapturedInPortal else { return }
        ball.isCapturedInPortal = true
        ball.setTrailPaused(true)
        ball.physicsBody?.isDynamic = false
        ball.physicsBody?.velocity = .zero

        portalIn.playActivationPulse()
        SynthSoundManager.shared.play(.portalWarp)
        HapticsManager.impact(.medium, enabled: hapticsEnabled)
        emitSparkBurst(at: portalIn.position, color: .purple, count: 14)

        let moveToCenter = SKAction.move(to: portalIn.position, duration: 0.14)
        let spinShrink = SKAction.group([
            SKAction.scale(to: 0.15, duration: 0.44),
            SKAction.rotate(byAngle: .pi * 4, duration: 0.44)
        ])

        ball.run(SKAction.sequence([
            moveToCenter,
            spinShrink,
            SKAction.run { [weak self, weak ball] in
                guard let self, let ball else { return }
                ball.position = self.portalOut.position
                ball.setScale(0.2)
                ball.physicsBody?.isDynamic = true
                ball.setTrailPaused(false)
                ball.isCapturedInPortal = false

                self.portalOut.playActivationPulse()
                self.emitSparkBurst(at: self.portalOut.position, color: .cyan, count: 18)

                ball.run(SKAction.scale(to: 1.0, duration: 0.15))
                ball.physicsBody?.velocity = CGVector(
                    dx: CGFloat.random(in: -440 ... -280),
                    dy: CGFloat.random(in: -340 ... -180)
                )

                self.addScore(base: 1200)
                self.chargeOverdrive(by: 15.0)
                self.damageBossShield(by: 24)
                self.onPortalWarpRecorded?()
                self.showBanner("PORTAL BOOST!", subtext: "量子虫洞跃迁", color: .purple)
            }
        ]))
    }

    private func handleSpinnerPass(ball: CyberBallNode) {
        let now = CACurrentMediaTime()
        guard now - ball.lastSpinnerHitTime > 0.18 else { return }
        ball.lastSpinnerHitTime = now

        let v = ball.physicsBody?.velocity ?? .zero
        let speed = hypot(v.dx, v.dy)
        spinner.triggerSpin(ballSpeed: speed)
        chargeOverdrive(by: 5.0)
    }

    private func handleCYBLaneHit(lane: CYBLaneNode) {
        guard !lane.isLit else {
            addScore(base: 150)
            SynthSoundManager.shared.play(.cybLane, volume: 0.5)
            return
        }
        lane.setLit(true)
        addScore(base: 450)
        chargeOverdrive(by: 10.0)
        damageBossShield(by: 15)

        if cybLanes.allSatisfy({ $0.isLit }) {
            hud.multiplier = min(10, hud.multiplier + 1)
            hud.kickbackCharged = true
            kickback.setCharged(true)
            SynthSoundManager.shared.play(.cybComplete)
            HapticsManager.notify(.success, enabled: hapticsEnabled)
            showBanner("MULTIPLIER x\(hud.multiplier)", subtext: "C-Y-B 通道全亮！", color: .cyan)

            run(SKAction.sequence([
                SKAction.wait(forDuration: 0.65),
                SKAction.run { [weak self] in
                    self?.cybLanes.forEach { $0.setLit(false) }
                }
            ]))
        } else {
            SynthSoundManager.shared.play(.cybLane)
        }
    }

    private func handleKickbackHit(ball: CyberBallNode) {
        guard hud.kickbackCharged else { return }
        hud.kickbackCharged = false
        kickback.setCharged(false)

        ball.physicsBody?.velocity = CGVector(dx: 45, dy: 980)
        emitSparkBurst(at: kickback.position, color: .systemPink, count: 16)
        SynthSoundManager.shared.play(.kickbackLaser)
        HapticsManager.impact(.heavy, enabled: hapticsEnabled)
        addScore(base: 800)
        onAchievementUnlock?(.kickbackSave)
        showBanner("KICKBACK LASER!", subtext: "左侧激光反推救球成功", color: .pink)
    }

    private func handleBallSaveHit(ball: CyberBallNode) {
        guard hud.ballSaveTimeRemaining > 0 else { return }
        ball.physicsBody?.velocity = CGVector(dx: CGFloat.random(in: -140...140), dy: 820)
        emitSparkBurst(at: ball.position, color: .green, count: 14)
        SynthSoundManager.shared.play(.ballSave)
        HapticsManager.impact(.medium, enabled: hapticsEnabled)
        showBanner("BALL SAVED!", subtext: "开局激光护盾已反弹", color: .green)
    }

    // MARK: - Boss 攻坚战逻辑
    private func damageBossShield(by amount: Double) {
        guard mode == .bossRaid, hud.bossShield > 0 else { return }
        hud.bossShield = max(0, hud.bossShield - amount)
        if hud.bossShield == 0 {
            bossNode?.updateShieldVisual(hasShield: false)
            SynthSoundManager.shared.play(.bossShieldBreak)
            HapticsManager.notify(.warning, enabled: hapticsEnabled)
            showBanner("SHIELD BROKEN!", subtext: "直击全息 Boss 核心！", color: .yellow)
        }
    }

    private func handleBossHit(ball: CyberBallNode, at point: CGPoint) {
        guard mode == .bossRaid, let boss = bossNode else { return }

        if let body = ball.physicsBody {
            let dx = ball.position.x - boss.position.x
            let dy = ball.position.y - boss.position.y
            let len = max(1, hypot(dx, dy))
            body.velocity = CGVector(dx: (dx / len) * 560, dy: (dy / len) * 560)
        }

        if hud.bossShield > 0 {
            hud.bossShield = max(0, hud.bossShield - 14)
            let brokenNow = hud.bossShield == 0
            boss.flashHit(shieldBroken: brokenNow)
            addScore(base: 350)
            if brokenNow {
                SynthSoundManager.shared.play(.bossShieldBreak)
                showBanner("SHIELD BROKEN!", subtext: "护盾已击碎，全力攻击核心！", color: .yellow)
            } else {
                SynthSoundManager.shared.play(.bossHit, volume: 0.65)
            }
        } else {
            // 破盾后直接撞击造成巨额伤害
            let dmg = hud.isOverdriveActive ? 42.0 : 28.0
            hud.bossHP = max(0, hud.bossHP - dmg)
            boss.flashHit(shieldBroken: false)
            addScore(base: 1500)
            emitSparkBurst(at: point, color: .systemPink, count: 16)
            backgroundLayer.emitImpactRipple(at: point, color: .systemPink)
            SynthSoundManager.shared.play(.bossHit)
            HapticsManager.impact(.heavy, enabled: hapticsEnabled)

            if hud.bossHP <= 0 {
                defeatCurrentBoss()
            }
        }
        pushHUD(force: true)
    }

    private func defeatCurrentBoss() {
        hud.bossesDefeatedThisRun += 1
        addScore(base: 5000 * hud.bossStage)
        onAchievementUnlock?(.firstBossKill)

        if let bossPos = bossNode?.position {
            emitSparkBurst(at: bossPos, color: .cyan, count: 32)
            emitSparkBurst(at: bossPos, color: .systemPink, count: 28)
        }

        SynthSoundManager.shared.play(.bossDefeated)
        HapticsManager.notify(.success, enabled: hapticsEnabled)
        showBanner("BOSS DEFEATED!", subtext: "进入 STAGE \(hud.bossStage + 1) · 奖励巨额积分", color: .pink)

        hud.bossStage += 1
        configureBossStats(stage: hud.bossStage)
    }

    private func triggerBossEMP() {
        hud.isEMPActive = true
        backgroundLayer.triggerEMPFlash()
        SynthSoundManager.shared.play(.empGlitch)
        HapticsManager.notify(.warning, enabled: hapticsEnabled)
        showBanner("EMP INTERFERENCE!", subtext: "全息 AI 释放电磁干扰", color: .cyan)

        run(SKAction.sequence([
            SKAction.wait(forDuration: 1.6),
            SKAction.run { [weak self] in
                self?.hud.isEMPActive = false
            }
        ]))
    }

    // MARK: - 过载多球模式 (CYBER OVERDRIVE)
    private func chargeOverdrive(by basePercent: Double) {
        guard !hud.isOverdriveActive else { return }
        hud.overdriveProgress = min(100.0, hud.overdriveProgress + basePercent * overdriveChargeMultiplier)
        if hud.overdriveProgress >= 100.0 {
            activateOverdriveMode()
        }
    }

    private func activateOverdriveMode() {
        hud.isOverdriveActive = true
        hud.overdriveProgress = 100.0
        hud.overdriveTimeRemaining = 18.0
        hud.multiballsTriggeredThisRun += 1
        backgroundLayer.setOverdriveFrenzy(true)

        spawnMultiballExtras()
        SynthSoundManager.shared.play(.overdriveAlarm)
        HapticsManager.notify(.success, enabled: hapticsEnabled)
        onAchievementUnlock?(.firstMultiball)
        showBanner("MULTIBALL!", subtext: "CYBER OVERDRIVE · 得分 x2 狂暴开启", color: .pink)
        pushHUD(force: true)
    }

    private func endOverdriveMode() {
        hud.isOverdriveActive = false
        hud.overdriveProgress = 0
        hud.overdriveTimeRemaining = 0
        backgroundLayer.setOverdriveFrenzy(false)
    }

    // MARK: - 弹珠掉落结算
    private func handleBallDrain(ball: CyberBallNode) {
        guard let idx = activeBalls.firstIndex(where: { $0 === ball }) else { return }
        activeBalls.remove(at: idx)
        stallTimers.removeValue(forKey: ObjectIdentifier(ball))
        ball.removeFromParent()

        hud.activeBallCount = activeBalls.count
        SynthSoundManager.shared.play(.ballDrain)

        // 若场上仍有其他多球存活，则继续战斗
        if !activeBalls.isEmpty {
            if activeBalls.count == 1 && hud.isOverdriveActive {
                endOverdriveMode()
            }
            pushHUD(force: true)
            return
        }

        // 最后一颗球掉落
        if hud.isOverdriveActive {
            endOverdriveMode()
        }

        switch mode {
        case .timeAttack:
            // 限时模式：不结束游戏，扣除 5 秒并重置当前连击
            hud.timeRemaining = max(0, hud.timeRemaining - 5.0)
            hud.comboCount = 0
            bumperComboCount = 0
            showBanner("-5.0s PENALTY!", subtext: "连击已重置 · 新弹珠已就绪", color: .yellow)
            if hud.timeRemaining <= 0 {
                finishGame()
            } else {
                spawnBallInLauncher()
            }

        case .classic, .bossRaid:
            hud.ballsRemaining -= 1
            hud.comboCount = 0
            bumperComboCount = 0
            if hud.ballsRemaining > 0 {
                showBanner("BALL LOST", subtext: "剩余弹珠: \(hud.ballsRemaining)", color: .orange)
                spawnBallInLauncher()
            } else {
                finishGame()
            }
        }
        pushHUD(force: true)
    }

    private func finishGame() {
        guard !isGameFinished else { return }
        isGameFinished = true
        hud.isGameOver = true
        motionManager.stopDeviceMotionUpdates()
        pushHUD(force: true)
        onGameOver?(hud.score, hud.bossesDefeatedThisRun)
    }

    // MARK: - 计分与粒子视觉辅助
    private func addScore(base: Int) {
        lastHitTime = CACurrentMediaTime()
        hud.comboCount += 1
        let overdriveFactor = hud.isOverdriveActive ? 2 : 1
        let earned = base * hud.multiplier * overdriveFactor
        hud.score += earned
    }

    private func emitSparkBurst(at pos: CGPoint, color: UIColor, count: Int) {
        let tex = ProceduralTextures.radialGlow(color: color, size: 18)
        for _ in 0..<count {
            let dot = SKSpriteNode(texture: tex, size: CGSize(width: 9, height: 9))
            dot.position = pos
            dot.blendMode = .add
            dot.zPosition = 25
            worldNode.addChild(dot)

            let angle = CGFloat.random(in: 0...(2 * .pi))
            let dist = CGFloat.random(in: 24...78)
            let dx = cos(angle) * dist
            let dy = sin(angle) * dist
            let anim = SKAction.group([
                SKAction.moveBy(x: dx, y: dy, duration: 0.34),
                SKAction.fadeOut(withDuration: 0.34),
                SKAction.scale(to: 0.2, duration: 0.34)
            ])
            dot.run(SKAction.sequence([anim, SKAction.removeFromParent()]))
        }
    }

    private func showBanner(_ text: String, subtext: String?, color: Color) {
        hud.bannerText = text
        hud.bannerSubtext = subtext
        hud.bannerColor = color
        hud.bannerID = UUID()
        pushHUD(force: true)
    }

    private func pushHUD(force: Bool) {
        let snapshot = hud
        DispatchQueue.main.async { [weak self] in
            self?.onHUDUpdate?(snapshot)
        }
    }
}
