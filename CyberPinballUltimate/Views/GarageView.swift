import SwiftUI

struct GarageView: View {
    enum GarageTab: String, CaseIterable, Identifiable {
        case skins = "弹珠皮肤"
        case themes = "动态背景"
        case upgrades = "硬件升级"
        var id: String { rawValue }
    }

    @ObservedObject var gameManager: GameManager
    let onClose: () -> Void
    @State private var selectedTab: GarageTab = .skins

    var body: some View {
        ZStack {
            AnimatedCyberBackdrop(accent: CyberColors.cyan)

            VStack(spacing: 14) {
                // 顶栏
                HStack {
                    Button {
                        SynthSoundManager.shared.play(.uiTap)
                        onClose()
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "chevron.left")
                            Text("返回")
                        }
                        .font(.system(size: 14, weight: .bold, design: .monospaced))
                        .foregroundColor(CyberColors.cyan)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(Capsule().fill(CyberColors.panel.opacity(0.85)))
                        .overlay(Capsule().stroke(CyberColors.cyan.opacity(0.6), lineWidth: 1))
                    }

                    Spacer()

                    Text("CYBER GARAGE")
                        .font(.system(size: 16, weight: .black, design: .monospaced))
                        .foregroundColor(.white)

                    Spacer()
                    CreditsBadge(credits: gameManager.credits)
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)

                // 顶部 Tab 切换
                HStack(spacing: 8) {
                    ForEach(GarageTab.allCases) { tab in
                        Button {
                            SynthSoundManager.shared.play(.uiTap)
                            withAnimation(.easeInOut(duration: 0.2)) {
                                selectedTab = tab
                            }
                        } label: {
                            Text(tab.rawValue)
                                .font(.system(size: 13, weight: .bold, design: .monospaced))
                                .foregroundColor(selectedTab == tab ? .black : .white.opacity(0.8))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 9)
                                .background(
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .fill(selectedTab == tab ? CyberColors.cyan : CyberColors.panel.opacity(0.75))
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .stroke(CyberColors.cyan.opacity(0.45), lineWidth: 1)
                                )
                        }
                    }
                }
                .padding(.horizontal, 16)

                // 内容区
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 14) {
                        switch selectedTab {
                        case .skins:
                            ForEach(BallSkin.allCases) { skin in
                                skinCard(skin)
                            }
                        case .themes:
                            ForEach(BackgroundTheme.allCases) { theme in
                                themeCard(theme)
                            }
                        case .upgrades:
                            ForEach(HardwareUpgradeType.allCases) { upgrade in
                                upgradeCard(upgrade)
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 24)
                }
            }
        }
    }

    // MARK: - 皮肤卡片 + 实时霓虹动画预览
    private func skinCard(_ skin: BallSkin) -> some View {
        let unlocked = gameManager.isSkinUnlocked(skin)
        let equipped = gameManager.selectedSkin == skin

        return CyberGlassCard(borderColor: equipped ? CyberColors.green : skin.primaryColor, cornerRadius: 16) {
            HStack(spacing: 14) {
                BallSkinLivePreview(skin: skin)
                    .frame(width: 78, height: 78)
                    .background(Color.black.opacity(0.55))
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(skin.primaryColor.opacity(0.6), lineWidth: 1)
                    )

                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Text(skin.name)
                            .font(.system(size: 16, weight: .black))
                            .foregroundColor(.white)
                        Text(skin.englishName)
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                            .foregroundColor(skin.primaryColor)
                    }
                    Text(skin.description)
                        .font(.system(size: 12))
                        .foregroundColor(.white.opacity(0.76))
                        .lineLimit(2)

                    HStack {
                        Spacer()
                        Button {
                            let ok = gameManager.purchaseOrSelectSkin(skin)
                            if ok {
                                SynthSoundManager.shared.play(.cybLane)
                                HapticsManager.impact(.medium, enabled: gameManager.settings.hapticsEnabled)
                            } else {
                                SynthSoundManager.shared.play(.nudgeWarning)
                                HapticsManager.notify(.error, enabled: gameManager.settings.hapticsEnabled)
                            }
                        } label: {
                            if equipped {
                                Label("已装备", systemImage: "checkmark.circle.fill")
                                    .font(.system(size: 12, weight: .bold, design: .monospaced))
                                    .foregroundColor(.black)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .background(Capsule().fill(CyberColors.green))
                            } else if unlocked {
                                Text("装备")
                                    .font(.system(size: 12, weight: .bold, design: .monospaced))
                                    .foregroundColor(.black)
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 6)
                                    .background(Capsule().fill(skin.primaryColor))
                            } else {
                                Text("解锁 \(skin.price) CR")
                                    .font(.system(size: 12, weight: .bold, design: .monospaced))
                                    .foregroundColor(gameManager.credits >= skin.price ? .black : .white.opacity(0.55))
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .background(
                                        Capsule().fill(gameManager.credits >= skin.price ? CyberColors.yellow : Color.gray.opacity(0.35))
                                    )
                            }
                        }
                    }
                }
            }
            .padding(14)
        }
    }

    // MARK: - 背景主题卡片 + 实时动画预览
    private func themeCard(_ theme: BackgroundTheme) -> some View {
        let unlocked = gameManager.isThemeUnlocked(theme)
        let equipped = gameManager.selectedTheme == theme

        return CyberGlassCard(borderColor: equipped ? CyberColors.green : theme.previewColors[1], cornerRadius: 16) {
            VStack(alignment: .leading, spacing: 10) {
                ThemeLivePreview(theme: theme)
                    .frame(height: 92)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(theme.previewColors[1].opacity(0.55), lineWidth: 1)
                    )

                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        HStack {
                            Text(theme.name)
                                .font(.system(size: 16, weight: .black))
                                .foregroundColor(.white)
                            Text(theme.englishName)
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                .foregroundColor(theme.previewColors[1])
                        }
                        Text(theme.description)
                            .font(.system(size: 12))
                            .foregroundColor(.white.opacity(0.76))
                    }
                    Spacer()
                }

                HStack {
                    Spacer()
                    Button {
                        let ok = gameManager.purchaseOrSelectTheme(theme)
                        if ok {
                            SynthSoundManager.shared.play(.cybLane)
                            HapticsManager.impact(.medium, enabled: gameManager.settings.hapticsEnabled)
                        } else {
                            SynthSoundManager.shared.play(.nudgeWarning)
                            HapticsManager.notify(.error, enabled: gameManager.settings.hapticsEnabled)
                        }
                    } label: {
                        if equipped {
                            Label("已应用", systemImage: "checkmark.circle.fill")
                                .font(.system(size: 12, weight: .bold, design: .monospaced))
                                .foregroundColor(.black)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 7)
                                .background(Capsule().fill(CyberColors.green))
                        } else if unlocked {
                            Text("应用主题")
                                .font(.system(size: 12, weight: .bold, design: .monospaced))
                                .foregroundColor(.black)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 7)
                                .background(Capsule().fill(theme.previewColors[1]))
                        } else {
                            Text("解锁 \(theme.price) CR")
                                .font(.system(size: 12, weight: .bold, design: .monospaced))
                                .foregroundColor(gameManager.credits >= theme.price ? .black : .white.opacity(0.55))
                                .padding(.horizontal, 14)
                                .padding(.vertical, 7)
                                .background(
                                    Capsule().fill(gameManager.credits >= theme.price ? CyberColors.yellow : Color.gray.opacity(0.35))
                                )
                        }
                    }
                }
            }
            .padding(14)
        }
    }

    // MARK: - 硬件升级卡片（3 级）
    private func upgradeCard(_ type: HardwareUpgradeType) -> some View {
        let level = gameManager.upgradeLevel(for: type)
        let nextCost = type.upgradeCost(fromCurrentLevel: level)

        return CyberGlassCard(borderColor: CyberColors.purple, cornerRadius: 16) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 12) {
                    Image(systemName: type.iconName)
                        .font(.title2)
                        .foregroundColor(CyberColors.cyan)
                        .frame(width: 44, height: 44)
                        .background(CyberColors.cyan.opacity(0.14))
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                    VStack(alignment: .leading, spacing: 2) {
                        Text(type.name)
                            .font(.system(size: 16, weight: .black))
                            .foregroundColor(.white)
                        Text("LEVEL \(level) / 3")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundColor(CyberColors.yellow)
                    }
                    Spacer()
                }

                Text(type.description)
                    .font(.system(size: 12))
                    .foregroundColor(.white.opacity(0.78))

                // 3 级进度展示
                HStack(spacing: 8) {
                    ForEach(0..<3, id: \.self) { idx in
                        let tierLevel = idx + 1
                        let active = tierLevel <= level
                        VStack(spacing: 4) {
                            RoundedRectangle(cornerRadius: 4)
                                .fill(active ? CyberColors.cyan : Color.white.opacity(0.14))
                                .frame(height: 6)
                            Text("Lv.\(tierLevel) \(type.tierLabels[idx])")
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                .foregroundColor(active ? .white : .white.opacity(0.45))
                        }
                    }
                }

                HStack {
                    Spacer()
                    if let cost = nextCost {
                        Button {
                            let ok = gameManager.purchaseUpgrade(type)
                            if ok {
                                SynthSoundManager.shared.play(.cybComplete)
                                HapticsManager.notify(.success, enabled: gameManager.settings.hapticsEnabled)
                            } else {
                                SynthSoundManager.shared.play(.nudgeWarning)
                                HapticsManager.notify(.error, enabled: gameManager.settings.hapticsEnabled)
                            }
                        } label: {
                            Text("升级至 Lv.\(level + 1) · \(cost) CR")
                                .font(.system(size: 12, weight: .bold, design: .monospaced))
                                .foregroundColor(gameManager.credits >= cost ? .black : .white.opacity(0.55))
                                .padding(.horizontal, 14)
                                .padding(.vertical, 7)
                                .background(
                                    Capsule().fill(gameManager.credits >= cost ? CyberColors.yellow : Color.gray.opacity(0.35))
                                )
                        }
                    } else {
                        Label("已满级 MAX", systemImage: "bolt.shield.fill")
                            .font(.system(size: 12, weight: .bold, design: .monospaced))
                            .foregroundColor(CyberColors.green)
                    }
                }
            }
            .padding(14)
        }
    }
}

// MARK: - 弹珠皮肤实时动画预览
private struct BallSkinLivePreview: View {
    let skin: BallSkin

    var body: some View {
        TimelineView(.animation) { timeline in
            Canvas { context, size in
                let t = timeline.date.timeIntervalSinceReferenceDate * 2.6
                let center = CGPoint(x: size.width / 2, y: size.height / 2)
                let orbitR: CGFloat = 18

                // 尾迹粒子
                for i in 1...8 {
                    let lagT = t - Double(i) * 0.14
                    let pt = CGPoint(
                        x: center.x + cos(lagT) * orbitR,
                        y: center.y + sin(lagT) * orbitR
                    )
                    let frac = 1.0 - Double(i) / 9.0
                    let r = CGFloat(8.5 * frac)

                    if skin == .matrixGlitch {
                        let rect = CGRect(x: pt.x - r * 0.7, y: pt.y - r * 0.7, width: r * 1.4, height: r * 1.4)
                        context.fill(Path(rect), with: .color(skin.primaryColor.opacity(frac * 0.7)))
                    } else {
                        let rect = CGRect(x: pt.x - r, y: pt.y - r, width: r * 2, height: r * 2)
                        context.fill(Path(ellipseIn: rect), with: .color(skin.primaryColor.opacity(frac * 0.55)))
                    }
                }

                // 球体核心
                let ballPt = CGPoint(x: center.x + cos(t) * orbitR, y: center.y + sin(t) * orbitR)
                let coreRect = CGRect(x: ballPt.x - 10, y: ballPt.y - 10, width: 20, height: 20)
                context.fill(
                    Path(ellipseIn: coreRect),
                    with: .radialGradient(
                        Gradient(colors: [.white, skin.primaryColor, skin.secondaryColor]),
                        center: CGPoint(x: ballPt.x - 2, y: ballPt.y - 2),
                        startRadius: 1,
                        endRadius: 11
                    )
                )
            }
        }
    }
}

// MARK: - 背景主题实时动画预览
private struct ThemeLivePreview: View {
    let theme: BackgroundTheme

    var body: some View {
        TimelineView(.animation) { timeline in
            Canvas { context, size in
                let t = timeline.date.timeIntervalSinceReferenceDate
                context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(theme.previewColors[0]))

                switch theme {
                case .nightCityGrid:
                    let horizonY = size.height * 0.45
                    var path = Path()
                    for i in -5...5 {
                        path.move(to: CGPoint(x: size.width / 2 + CGFloat(i) * 10, y: horizonY))
                        path.addLine(to: CGPoint(x: size.width / 2 + CGFloat(i) * 42, y: size.height))
                    }
                    let phase = t.truncatingRemainder(dividingBy: 1.0)
                    for r in 0..<5 {
                        let frac = (CGFloat(r) + CGFloat(phase)) / 5.0
                        let y = horizonY + pow(frac, 1.7) * (size.height - horizonY)
                        path.move(to: CGPoint(x: 0, y: y))
                        path.addLine(to: CGPoint(x: size.width, y: y))
                    }
                    context.stroke(path, with: .color(CyberColors.cyan.opacity(0.6)), lineWidth: 1)

                case .dataRain:
                    for col in 0..<18 {
                        let x = CGFloat(col) * (size.width / 18) + 6
                        let speed = 35.0 + Double((col * 17) % 30)
                        let y = CGFloat((t * speed + Double(col) * 23).truncatingRemainder(dividingBy: Double(size.height + 24))) - 12
                        let rect = CGRect(x: x, y: y, width: 4, height: 14)
                        context.fill(Path(rect), with: .color(CyberColors.green.opacity(0.75)))
                    }

                case .pulseNebula:
                    let center = CGPoint(x: size.width * 0.5, y: size.height * 0.5)
                    for i in 0..<3 {
                        let phase = (t * 0.65 + Double(i) * 0.33).truncatingRemainder(dividingBy: 1.0)
                        let r = CGFloat(phase) * (size.width * 0.45)
                        let rect = CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2)
                        context.stroke(Path(ellipseIn: rect), with: .color(theme.previewColors[1].opacity(1.0 - phase)), lineWidth: 2)
                    }
                }
            }
        }
    }
}
