import SwiftUI

struct MainMenuView: View {
    @ObservedObject var gameManager: GameManager
    @Binding var selectedMode: GameMode
    let onStartGame: () -> Void
    let onOpenGarage: () -> Void
    let onOpenAchievements: () -> Void
    let onOpenSettings: () -> Void

    var body: some View {
        ZStack {
            AnimatedCyberBackdrop(accent: selectedMode.accentColor)

            VStack(spacing: 16) {
                // 顶部状态栏
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("SYSTEM ONLINE // V2.6")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .foregroundColor(CyberColors.cyan.opacity(0.78))
                        Text("SKIN: \(gameManager.selectedSkin.name)")
                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                            .foregroundColor(.white.opacity(0.72))
                    }
                    Spacer()
                    CreditsBadge(credits: gameManager.credits)
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)

                // 故障风主标题
                VStack(spacing: 2) {
                    GlitchTitleText(title: "CYBER PINBALL", fontSize: 32)
                    HStack(spacing: 8) {
                        Rectangle()
                            .fill(CyberColors.pink)
                            .frame(width: 28, height: 2)
                        Text("ULTIMATE EDITION")
                            .font(.system(size: 12, weight: .heavy, design: .monospaced))
                            .tracking(4)
                            .foregroundColor(CyberColors.yellow)
                        Rectangle()
                            .fill(CyberColors.pink)
                            .frame(width: 28, height: 2)
                    }
                }
                .padding(.top, 4)

                // 模式快捷标签
                HStack(spacing: 8) {
                    ForEach(GameMode.allCases) { mode in
                        Button {
                            SynthSoundManager.shared.play(.uiTap)
                            withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                                selectedMode = mode
                            }
                        } label: {
                            Text(mode.title)
                                .font(.system(size: 12, weight: .bold, design: .monospaced))
                                .foregroundColor(selectedMode == mode ? .black : .white.opacity(0.78))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(
                                    Capsule()
                                        .fill(selectedMode == mode ? mode.accentColor : CyberColors.panel.opacity(0.75))
                                )
                                .overlay(
                                    Capsule().stroke(mode.accentColor.opacity(0.65), lineWidth: 1)
                                )
                        }
                    }
                }

                // 可滑动切换的模式卡片轮播
                TabView(selection: $selectedMode) {
                    ForEach(GameMode.allCases) { mode in
                        modeCard(for: mode)
                            .padding(.horizontal, 20)
                            .tag(mode)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .frame(height: 245)

                // 主操作：开始游戏
                Button {
                    SynthSoundManager.shared.play(.orbitBoost)
                    HapticsManager.impact(.heavy, enabled: gameManager.settings.hapticsEnabled)
                    onStartGame()
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "play.fill")
                            .font(.title3)
                        Text("启动弹珠台 // LAUNCH")
                            .font(.system(size: 17, weight: .black, design: .monospaced))
                    }
                    .foregroundColor(.black)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [selectedMode.accentColor, .white.opacity(0.9), selectedMode.accentColor],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                    )
                    .shadow(color: selectedMode.accentColor.opacity(0.75), radius: 14, x: 0, y: 0)
                }
                .padding(.horizontal, 24)

                // 底部三大功能入口
                HStack(spacing: 12) {
                    menuTileButton(
                        title: "车库升级",
                        subtitle: "GARAGE",
                        icon: "wrench.and.screwdriver.fill",
                        color: CyberColors.cyan,
                        badgeCount: 0,
                        action: onOpenGarage
                    )
                    menuTileButton(
                        title: "任务成就",
                        subtitle: "MISSIONS",
                        icon: "trophy.fill",
                        color: CyberColors.yellow,
                        badgeCount: gameManager.unclaimedAchievementCount,
                        action: onOpenAchievements
                    )
                    menuTileButton(
                        title: "系统设置",
                        subtitle: "SETTINGS",
                        icon: "slider.horizontal.3",
                        color: CyberColors.pink,
                        badgeCount: 0,
                        action: onOpenSettings
                    )
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 16)
            }
        }
    }

    private func modeCard(for mode: GameMode) -> some View {
        CyberGlassCard(borderColor: mode.accentColor, cornerRadius: 20) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Image(systemName: mode.iconName)
                        .font(.title2)
                        .foregroundColor(mode.accentColor)
                        .frame(width: 42, height: 42)
                        .background(mode.accentColor.opacity(0.16))
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                    VStack(alignment: .leading, spacing: 2) {
                        Text(mode.subtitle)
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .foregroundColor(mode.accentColor)
                        Text(mode.title)
                            .font(.system(size: 22, weight: .black, design: .rounded))
                            .foregroundColor(.white)
                    }
                    Spacer()
                }

                Text(mode.description)
                    .font(.system(size: 13))
                    .foregroundColor(.white.opacity(0.84))
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)

                Spacer(minLength: 4)

                Divider().background(mode.accentColor.opacity(0.35))

                HStack {
                    Label("历史最高分", systemImage: "crown.fill")
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                        .foregroundColor(CyberColors.yellow)
                    Spacer()
                    Text("\(gameManager.highScore(for: mode))")
                        .font(.system(size: 20, weight: .black, design: .monospaced))
                        .foregroundColor(.white)
                }
            }
            .padding(18)
        }
    }

    private func menuTileButton(
        title: String,
        subtitle: String,
        icon: String,
        color: Color,
        badgeCount: Int,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            SynthSoundManager.shared.play(.uiTap)
            action()
        } label: {
            CyberGlassCard(borderColor: color, cornerRadius: 14) {
                ZStack(alignment: .topTrailing) {
                    VStack(spacing: 6) {
                        Image(systemName: icon)
                            .font(.title3)
                            .foregroundColor(color)
                        Text(title)
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(.white)
                        Text(subtitle)
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                            .foregroundColor(color.opacity(0.8))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)

                    if badgeCount > 0 {
                        Text("\(badgeCount)")
                            .font(.system(size: 10, weight: .black, design: .monospaced))
                            .foregroundColor(.black)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(CyberColors.yellow))
                            .offset(x: -6, y: 6)
                    }
                }
            }
        }
    }
}
