import SwiftUI
import SpriteKit
import UIKit

struct GameView: View {
    @ObservedObject var gameManager: GameManager
    let mode: GameMode
    let onFinishRun: (GameManager.RunResult) -> Void
    let onExitToMenu: () -> Void

    @State private var scene: CyberPinballScene?
    @State private var hud = PinballHUDState()
    @State private var isPaused = false
    @State private var activeBannerText: String?
    @State private var activeBannerSubtext: String?
    @State private var activeBannerColor: Color = CyberColors.cyan
    @State private var bannerOpacity: Double = 0
    @State private var bannerScale: CGFloat = 0.75
    @State private var bannerHideTask: Task<Void, Never>?

    var body: some View {
        ZStack {
            Color(red: 0.015, green: 0.012, blue: 0.05).ignoresSafeArea()

            VStack(spacing: 6) {
                topHUDPanel
                    .padding(.horizontal, 10)
                    .padding(.top, 4)

                // 主弹珠台区域 + 多点触控层 + 发球蓄力条 + 中央弹窗
                ZStack {
                    if let scene {
                        PinballSKViewRepresentable(scene: scene)
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .stroke(
                                        hud.isOverdriveActive ? CyberColors.pink : mode.accentColor.opacity(0.65),
                                        lineWidth: hud.isOverdriveActive ? 2.5 : 1.5
                                    )
                            )

                        MultiTouchPinballOverlay(
                            nudgeEnabled: gameManager.settings.nudgeTouchEnabled,
                            onLeftFlipper: { scene.setLeftFlipper($0) },
                            onRightFlipper: { scene.setRightFlipper($0) },
                            onNudge: { scene.triggerNudge(directionX: $0) }
                        )
                    }

                    // 顶部轻触晃台提示 & 底部挡板触控指示
                    VStack {
                        if gameManager.settings.nudgeTouchEnabled {
                            HStack {
                                nudgePill(text: "◀ 轻触晃台", warnings: hud.nudgeWarnings)
                                Spacer()
                                nudgePill(text: "轻触晃台 ▶", warnings: hud.nudgeWarnings)
                            }
                            .padding(.horizontal, 12)
                            .padding(.top, 6)
                            .allowsHitTesting(false)
                        }
                        Spacer()

                        HStack {
                            flipperHintPill(label: "L-FLIPPER", color: CyberColors.cyan)
                            Spacer()
                            flipperHintPill(label: "R-FLIPPER", color: CyberColors.pink)
                        }
                        .padding(.horizontal, 14)
                        .padding(.bottom, 8)
                        .allowsHitTesting(false)
                    }

                    // 右侧发球蓄力条
                    if hud.isBallInLauncher, let scene {
                        HStack {
                            Spacer()
                            plungerControlBar(scene: scene)
                                .padding(.trailing, 8)
                        }
                    }

                    // 中央赛博动态大字弹窗
                    if let text = activeBannerText {
                        VStack(spacing: 4) {
                            Text(text)
                                .font(.system(size: 28, weight: .black, design: .monospaced))
                                .foregroundColor(.white)
                                .shadow(color: activeBannerColor, radius: 12)
                            if let sub = activeBannerSubtext {
                                Text(sub)
                                    .font(.system(size: 12, weight: .bold, design: .monospaced))
                                    .foregroundColor(activeBannerColor)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 3)
                                    .background(Capsule().fill(Color.black.opacity(0.65)))
                            }
                        }
                        .padding(.horizontal, 20)
                        .padding(.vertical, 12)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(Color.black.opacity(0.62))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .stroke(activeBannerColor, lineWidth: 2)
                                )
                        )
                        .scaleEffect(bannerScale)
                        .opacity(bannerOpacity)
                        .allowsHitTesting(false)
                    }

                    // Boss EMP 屏幕故障闪烁叠加
                    if hud.isEMPActive {
                        EMPGlitchOverlay()
                            .allowsHitTesting(false)
                    }
                }
                .padding(.horizontal, 6)
                .padding(.bottom, 6)
            }

            if isPaused {
                pauseOverlay
            }
        }
        .onAppear {
            setupScene()
        }
        .onDisappear {
            bannerHideTask?.cancel()
            scene?.setGamePaused(true)
            scene?.stopMotionUpdates()
        }
    }

    // MARK: - 顶部毛玻璃 HUD
    private var topHUDPanel: some View {
        CyberGlassCard(borderColor: hud.isTilted ? .red : mode.accentColor, cornerRadius: 14) {
            VStack(spacing: 6) {
                HStack(spacing: 10) {
                    // 分数与倍率
                    VStack(alignment: .leading, spacing: 1) {
                        HStack(spacing: 6) {
                            Text("\(hud.score)")
                                .font(.system(size: 22, weight: .black, design: .monospaced))
                                .foregroundColor(.white)
                                .contentTransition(.numericText())
                            Text("x\(hud.multiplier)")
                                .font(.system(size: 12, weight: .black, design: .monospaced))
                                .foregroundColor(.black)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Capsule().fill(CyberColors.yellow))
                        }
                        HStack(spacing: 8) {
                            if hud.comboCount > 1 {
                                Text("COMBO \(hud.comboCount)")
                                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                                    .foregroundColor(CyberColors.cyan)
                            }
                            if hud.ballSaveTimeRemaining > 0 {
                                Label("\(Int(ceil(hud.ballSaveTimeRemaining)))s", systemImage: "shield.fill")
                                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                                    .foregroundColor(CyberColors.green)
                            }
                            Text(hud.kickbackCharged ? "KB:ON" : "KB:OFF")
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                .foregroundColor(hud.kickbackCharged ? CyberColors.pink : .gray)
                        }
                    }

                    Spacer()

                    // 模式专属状态
                    modeStatusWidget

                    // 暂停按钮
                    Button {
                        SynthSoundManager.shared.play(.uiTap)
                        togglePause(true)
                    } label: {
                        Image(systemName: "pause.fill")
                            .font(.subheadline.bold())
                            .foregroundColor(.white)
                            .frame(width: 34, height: 34)
                            .background(Circle().fill(Color.white.opacity(0.12)))
                            .overlay(Circle().stroke(mode.accentColor.opacity(0.6), lineWidth: 1))
                    }
                }

                // Boss 血条与护盾条 (Boss Raid)
                if mode == .bossRaid {
                    VStack(spacing: 4) {
                        HStack {
                            Text("AI BOSS STAGE \(hud.bossStage)")
                                .font(.system(size: 10, weight: .black, design: .monospaced))
                                .foregroundColor(CyberColors.pink)
                            Spacer()
                            Text("EMP: \(Int(ceil(hud.empCountdown)))s")
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                .foregroundColor(hud.empCountdown <= 5 ? CyberColors.yellow : CyberColors.cyan)
                        }
                        HStack(spacing: 6) {
                            progressBar(
                                ratio: hud.bossMaxShield > 0 ? hud.bossShield / hud.bossMaxShield : 0,
                                color: CyberColors.cyan,
                                label: "SHIELD"
                            )
                            progressBar(
                                ratio: hud.bossMaxHP > 0 ? hud.bossHP / hud.bossMaxHP : 0,
                                color: CyberColors.pink,
                                label: "CORE HP"
                            )
                        }
                    }
                }

                // 过载进度条 (CYBER OVERDRIVE)
                HStack(spacing: 8) {
                    Text(hud.isOverdriveActive ? "OVERDRIVE x2!" : "OVERDRIVE")
                        .font(.system(size: 9, weight: .black, design: .monospaced))
                        .foregroundColor(hud.isOverdriveActive ? CyberColors.pink : CyberColors.cyan)
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color.white.opacity(0.12))
                            let ratio = hud.isOverdriveActive
                                ? max(0, min(1, hud.overdriveTimeRemaining / 18.0))
                                : max(0, min(1, hud.overdriveProgress / 100.0))
                            Capsule()
                                .fill(
                                    LinearGradient(
                                        colors: hud.isOverdriveActive
                                            ? [CyberColors.pink, CyberColors.yellow]
                                            : [CyberColors.cyan, CyberColors.purple],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .frame(width: geo.size.width * ratio)
                        }
                    }
                    .frame(height: 7)
                    Text(hud.isOverdriveActive ? "\(Int(ceil(hud.overdriveTimeRemaining)))s" : "\(Int(hud.overdriveProgress))%")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundColor(.white.opacity(0.85))
                        .frame(width: 34, alignment: .trailing)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
        }
    }

    @ViewBuilder
    private var modeStatusWidget: some View {
        switch mode {
        case .classic:
            VStack(alignment: .trailing, spacing: 2) {
                Text("BALLS")
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundColor(.white.opacity(0.6))
                HStack(spacing: 4) {
                    ForEach(0..<3, id: \.self) { i in
                        Circle()
                            .fill(i < hud.ballsRemaining ? CyberColors.cyan : Color.white.opacity(0.18))
                            .frame(width: 10, height: 10)
                            .shadow(color: i < hud.ballsRemaining ? CyberColors.cyan : .clear, radius: 4)
                    }
                }
            }
        case .timeAttack:
            VStack(alignment: .trailing, spacing: 1) {
                Text("TIME LEFT")
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundColor(.white.opacity(0.6))
                Text(String(format: "%.1fs", hud.timeRemaining))
                    .font(.system(size: 16, weight: .black, design: .monospaced))
                    .foregroundColor(hud.timeRemaining <= 15 ? .red : CyberColors.yellow)
            }
        case .bossRaid:
            VStack(alignment: .trailing, spacing: 2) {
                Text("BALLS")
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundColor(.white.opacity(0.6))
                Text("\(hud.ballsRemaining)")
                    .font(.system(size: 16, weight: .black, design: .monospaced))
                    .foregroundColor(CyberColors.pink)
            }
        }
    }

    private func progressBar(ratio: Double, color: Color, label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.12))
                    Capsule()
                        .fill(color)
                        .frame(width: geo.size.width * max(0, min(1, ratio)))
                }
            }
            .frame(height: 6)
            Text(label)
                .font(.system(size: 8, weight: .bold, design: .monospaced))
                .foregroundColor(color.opacity(0.85))
        }
    }

    // MARK: - 右侧发球蓄力条
    private func plungerControlBar(scene: CyberPinballScene) -> some View {
        VStack(spacing: 6) {
            Text("蓄力\n发球")
                .font(.system(size: 10, weight: .black, design: .monospaced))
                .multilineTextAlignment(.center)
                .foregroundColor(CyberColors.yellow)

            ZStack(alignment: .bottom) {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(CyberColors.panel.opacity(0.85))
                    .frame(width: 44, height: 150)
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(CyberColors.yellow.opacity(0.85), lineWidth: 1.8)
                    )

                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [CyberColors.green, CyberColors.yellow, CyberColors.pink],
                            startPoint: .bottom,
                            endPoint: .top
                        )
                    )
                    .frame(width: 36, height: max(12, 142 * hud.plungerCharge))
                    .padding(.bottom, 4)

                Image(systemName: "arrow.up.circle.fill")
                    .font(.title3)
                    .foregroundColor(.white)
                    .padding(.bottom, 10)
            }
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in
                        scene.setPlungerCharging(true)
                    }
                    .onEnded { _ in
                        scene.setPlungerCharging(false)
                    }
            )
        }
    }

    private func nudgePill(text: String, warnings: Int) -> some View {
        Text(warnings > 0 ? "\(text) [\(warnings)/3]" : text)
            .font(.system(size: 9, weight: .bold, design: .monospaced))
            .foregroundColor(warnings > 0 ? .orange : .white.opacity(0.45))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Capsule().fill(Color.black.opacity(0.35)))
    }

    private func flipperHintPill(label: String, color: Color) -> some View {
        Text(label)
            .font(.system(size: 10, weight: .bold, design: .monospaced))
            .foregroundColor(color.opacity(0.6))
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(Capsule().fill(Color.black.opacity(0.35)))
    }

    // MARK: - 暂停弹窗
    private var pauseOverlay: some View {
        ZStack {
            Color.black.opacity(0.72).ignoresSafeArea()
            CyberGlassCard(borderColor: CyberColors.cyan, cornerRadius: 20) {
                VStack(spacing: 16) {
                    Text("GAME PAUSED")
                        .font(.system(size: 24, weight: .black, design: .monospaced))
                        .foregroundColor(.white)

                    Button {
                        SynthSoundManager.shared.play(.uiTap)
                        togglePause(false)
                    } label: {
                        Text("继续游戏 // RESUME")
                            .font(.system(size: 15, weight: .black, design: .monospaced))
                            .foregroundColor(.black)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 13)
                            .background(RoundedRectangle(cornerRadius: 12).fill(CyberColors.cyan))
                    }

                    Button {
                        SynthSoundManager.shared.play(.uiTap)
                        togglePause(false)
                        setupScene()
                    } label: {
                        Text("重新开始 // RESTART")
                            .font(.system(size: 14, weight: .bold, design: .monospaced))
                            .foregroundColor(CyberColors.yellow)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(RoundedRectangle(cornerRadius: 12).fill(CyberColors.panel))
                            .overlay(RoundedRectangle(cornerRadius: 12).stroke(CyberColors.yellow.opacity(0.7), lineWidth: 1))
                    }

                    Button {
                        SynthSoundManager.shared.play(.uiTap)
                        togglePause(false)
                        onExitToMenu()
                    } label: {
                        Text("返回主菜单 // QUIT")
                            .font(.system(size: 14, weight: .bold, design: .monospaced))
                            .foregroundColor(CyberColors.pink)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(RoundedRectangle(cornerRadius: 12).fill(CyberColors.panel))
                            .overlay(RoundedRectangle(cornerRadius: 12).stroke(CyberColors.pink.opacity(0.7), lineWidth: 1))
                    }
                }
                .padding(24)
            }
            .padding(.horizontal, 36)
        }
    }

    // MARK: - 场景配置与回调
    private func setupScene() {
        SynthSoundManager.shared.isSoundEnabled = gameManager.settings.soundEnabled
        let newScene = CyberPinballScene(
            mode: mode,
            skin: gameManager.selectedSkin,
            theme: gameManager.selectedTheme,
            ballSaveDuration: gameManager.laserShieldDuration,
            overdriveChargeMultiplier: gameManager.overdriveChargeMultiplier,
            soundEnabled: gameManager.settings.soundEnabled,
            hapticsEnabled: gameManager.settings.hapticsEnabled,
            motionNudgeEnabled: gameManager.settings.motionNudgeEnabled
        )
        newScene.onHUDUpdate = { updated in
            let prevBannerID = self.hud.bannerID
            self.hud = updated
            if updated.bannerID != prevBannerID, let text = updated.bannerText {
                triggerBanner(text: text, subtext: updated.bannerSubtext, color: updated.bannerColor)
            }
        }
        newScene.onAchievementUnlock = { id in
            Task { @MainActor in
                gameManager.unlockAchievement(id)
            }
        }
        newScene.onPortalWarpRecorded = {
            Task { @MainActor in
                gameManager.recordPortalWarp()
            }
        }
        newScene.onGameOver = { finalScore, bossesDefeated in
            Task { @MainActor in
                let result = gameManager.finalizeRun(mode: mode, score: finalScore, bossesDefeated: bossesDefeated)
                onFinishRun(result)
            }
        }
        self.scene = newScene
    }

    private func togglePause(_ paused: Bool) {
        isPaused = paused
        scene?.setGamePaused(paused)
    }

    private func triggerBanner(text: String, subtext: String?, color: Color) {
        bannerHideTask?.cancel()
        activeBannerText = text
        activeBannerSubtext = subtext
        activeBannerColor = color
        bannerScale = 0.72
        bannerOpacity = 0.0

        withAnimation(.spring(response: 0.25, dampingFraction: 0.65)) {
            bannerScale = 1.0
            bannerOpacity = 1.0
        }

        bannerHideTask = Task {
            try? await Task.sleep(nanoseconds: 1_250_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.25)) {
                bannerOpacity = 0.0
            }
            try? await Task.sleep(nanoseconds: 260_000_000)
            guard !Task.isCancelled else { return }
            activeBannerText = nil
        }
    }
}

// MARK: - SpriteKit 视图桥接 (120Hz + 多点触控)
private struct PinballSKViewRepresentable: UIViewRepresentable {
    let scene: CyberPinballScene

    func makeUIView(context: Context) -> SKView {
        let skView = SKView()
        skView.isMultipleTouchEnabled = true
        skView.ignoresSiblingOrder = true
        skView.preferredFramesPerSecond = 120
        skView.backgroundColor = .clear
        skView.presentScene(scene)
        return skView
    }

    func updateUIView(_ uiView: SKView, context: Context) {
        if uiView.scene !== scene {
            uiView.presentScene(scene)
        }
    }
}

// MARK: - 独立多点触控交互层（支持同时按住左右挡板及上部 Nudge）
private struct MultiTouchPinballOverlay: UIViewRepresentable {
    let nudgeEnabled: Bool
    let onLeftFlipper: (Bool) -> Void
    let onRightFlipper: (Bool) -> Void
    let onNudge: (CGFloat) -> Void

    func makeUIView(context: Context) -> TouchPadUIView {
        let view = TouchPadUIView()
        view.isMultipleTouchEnabled = true
        view.backgroundColor = .clear
        view.nudgeEnabled = nudgeEnabled
        view.onLeftFlipper = onLeftFlipper
        view.onRightFlipper = onRightFlipper
        view.onNudge = onNudge
        return view
    }

    func updateUIView(_ uiView: TouchPadUIView, context: Context) {
        uiView.nudgeEnabled = nudgeEnabled
        uiView.onLeftFlipper = onLeftFlipper
        uiView.onRightFlipper = onRightFlipper
        uiView.onNudge = onNudge
    }

    final class TouchPadUIView: UIView {
        var nudgeEnabled = true
        var onLeftFlipper: ((Bool) -> Void)?
        var onRightFlipper: ((Bool) -> Void)?
        var onNudge: ((CGFloat) -> Void)?

        private var leftTouches = Set<ObjectIdentifier>()
        private var rightTouches = Set<ObjectIdentifier>()

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
            for touch in touches {
                let pt = touch.location(in: self)
                let isLeft = pt.x < bounds.width * 0.5
                let isLowerZone = pt.y > bounds.height * 0.42

                if isLowerZone {
                    let key = ObjectIdentifier(touch)
                    if isLeft {
                        leftTouches.insert(key)
                    } else {
                        rightTouches.insert(key)
                    }
                } else if nudgeEnabled {
                    onNudge?(isLeft ? -1.0 : 1.0)
                }
            }
            syncFlippers()
        }

        override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
            for touch in touches {
                let key = ObjectIdentifier(touch)
                guard leftTouches.contains(key) || rightTouches.contains(key) else { continue }
                let pt = touch.location(in: self)
                let isLeft = pt.x < bounds.width * 0.5
                if isLeft {
                    rightTouches.remove(key)
                    leftTouches.insert(key)
                } else {
                    leftTouches.remove(key)
                    rightTouches.insert(key)
                }
            }
            syncFlippers()
        }

        override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
            removeTouches(touches)
        }

        override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
            removeTouches(touches)
        }

        private func removeTouches(_ touches: Set<UITouch>) {
            for touch in touches {
                let key = ObjectIdentifier(touch)
                leftTouches.remove(key)
                rightTouches.remove(key)
            }
            syncFlippers()
        }

        private func syncFlippers() {
            onLeftFlipper?(!leftTouches.isEmpty)
            onRightFlipper?(!rightTouches.isEmpty)
        }
    }
}

// MARK: - EMP 屏幕故障闪烁特效
private struct EMPGlitchOverlay: View {
    var body: some View {
        TimelineView(.animation) { timeline in
            Canvas { context, size in
                let t = timeline.date.timeIntervalSinceReferenceDate
                let step = Int(t * 24)
                for i in 0..<8 {
                    let seed = (step * 31 + i * 17)
                    let y = CGFloat(seed % Int(max(1, size.height)))
                    let h = CGFloat(4 + (seed % 14))
                    let color = i % 2 == 0 ? CyberColors.cyan.opacity(0.28) : CyberColors.pink.opacity(0.28)
                    context.fill(Path(CGRect(x: 0, y: y, width: size.width, height: h)), with: .color(color))
                }
            }
        }
    }
}
