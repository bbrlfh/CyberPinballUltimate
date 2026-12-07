import SwiftUI

struct GameOverView: View {
    let result: GameManager.RunResult
    let creditsMultiplier: Double
    let onRestart: () -> Void
    let onMainMenu: () -> Void

    var body: some View {
        ZStack {
            AnimatedCyberBackdrop(accent: result.mode.accentColor)

            VStack(spacing: 20) {
                Spacer()

                VStack(spacing: 6) {
                    Text(result.mode.subtitle)
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                        .foregroundColor(result.mode.accentColor)
                    GlitchTitleText(title: "GAME OVER", fontSize: 34)
                }

                CyberGlassCard(borderColor: result.isNewHighScore ? CyberColors.yellow : result.mode.accentColor, cornerRadius: 20) {
                    VStack(spacing: 16) {
                        if result.isNewHighScore {
                            Label("NEW HIGH SCORE // 刷新纪录", systemImage: "crown.fill")
                                .font(.system(size: 13, weight: .black, design: .monospaced))
                                .foregroundColor(.black)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 6)
                                .background(Capsule().fill(CyberColors.yellow))
                                .shadow(color: CyberColors.yellow.opacity(0.75), radius: 10)
                        }

                        VStack(spacing: 4) {
                            Text("本局最终得分")
                                .font(.system(size: 12, weight: .bold, design: .monospaced))
                                .foregroundColor(.white.opacity(0.68))
                            Text("\(result.score)")
                                .font(.system(size: 44, weight: .black, design: .monospaced))
                                .foregroundColor(.white)
                                .shadow(color: result.mode.accentColor.opacity(0.7), radius: 10)
                        }

                        Divider().background(Color.white.opacity(0.2))

                        HStack {
                            statColumn(
                                title: "历史最高分",
                                value: "\(max(result.score, result.previousBest))",
                                color: CyberColors.cyan
                            )
                            Spacer()
                            if result.mode == .bossRaid {
                                statColumn(
                                    title: "击败 BOSS",
                                    value: "\(result.bossesDefeated)",
                                    color: CyberColors.pink
                                )
                                Spacer()
                            }
                            statColumn(
                                title: creditsMultiplier > 1.0 ? "获赠点数 (x\(String(format: "%.1f", creditsMultiplier)))" : "获赠点数",
                                value: "+\(result.earnedCredits) CR",
                                color: CyberColors.yellow
                            )
                        }
                    }
                    .padding(22)
                }
                .padding(.horizontal, 22)

                VStack(spacing: 12) {
                    Button {
                        SynthSoundManager.shared.play(.orbitBoost)
                        onRestart()
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "arrow.counterclockwise")
                            Text("再来一局 // PLAY AGAIN")
                        }
                        .font(.system(size: 16, weight: .black, design: .monospaced))
                        .foregroundColor(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 15)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(result.mode.accentColor)
                        )
                        .shadow(color: result.mode.accentColor.opacity(0.65), radius: 12)
                    }

                    Button {
                        SynthSoundManager.shared.play(.uiTap)
                        onMainMenu()
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "house.fill")
                            Text("返回主菜单 // MAIN MENU")
                        }
                        .font(.system(size: 14, weight: .bold, design: .monospaced))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(CyberColors.panel.opacity(0.85))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(Color.white.opacity(0.35), lineWidth: 1)
                        )
                    }
                }
                .padding(.horizontal, 24)

                Spacer()
            }
        }
    }

    private func statColumn(title: String, value: String, color: Color) -> some View {
        VStack(alignment: .center, spacing: 4) {
            Text(title)
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .foregroundColor(.white.opacity(0.65))
            Text(value)
                .font(.system(size: 18, weight: .black, design: .monospaced))
                .foregroundColor(color)
        }
    }
}
