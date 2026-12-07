import SwiftUI

struct AchievementsView: View {
    @ObservedObject var gameManager: GameManager
    let onClose: () -> Void

    var body: some View {
        ZStack {
            AnimatedCyberBackdrop(accent: CyberColors.yellow)

            VStack(spacing: 14) {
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
                        .foregroundColor(CyberColors.yellow)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(Capsule().fill(CyberColors.panel.opacity(0.85)))
                        .overlay(Capsule().stroke(CyberColors.yellow.opacity(0.6), lineWidth: 1))
                    }

                    Spacer()

                    Text("MISSIONS // ACHIEVEMENTS")
                        .font(.system(size: 15, weight: .black, design: .monospaced))
                        .foregroundColor(.white)

                    Spacer()
                    CreditsBadge(credits: gameManager.credits)
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 12) {
                        ForEach(gameManager.orderedAchievements) { state in
                            achievementCard(state)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 24)
                }
            }
        }
    }

    private func achievementCard(_ state: AchievementState) -> some View {
        let info = state.id
        let border: Color = state.isClaimed
            ? CyberColors.green.opacity(0.5)
            : (state.isCompleted ? CyberColors.yellow : CyberColors.cyan.opacity(0.45))

        return CyberGlassCard(borderColor: border, cornerRadius: 16) {
            HStack(spacing: 14) {
                Image(systemName: info.iconName)
                    .font(.title2)
                    .foregroundColor(state.isCompleted ? CyberColors.yellow : .white.opacity(0.45))
                    .frame(width: 48, height: 48)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill((state.isCompleted ? CyberColors.yellow : Color.white).opacity(0.12))
                    )

                VStack(alignment: .leading, spacing: 4) {
                    Text(info.title)
                        .font(.system(size: 16, weight: .black))
                        .foregroundColor(.white)
                    Text(info.description)
                        .font(.system(size: 12))
                        .foregroundColor(.white.opacity(0.78))
                    if info == .portalMaster && !state.isCompleted {
                        Text("进度: \(min(5, gameManager.totalPortalWarps)) / 5 次")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundColor(CyberColors.cyan)
                    }
                }

                Spacer()

                if state.isClaimed {
                    Label("已领取", systemImage: "checkmark.seal.fill")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundColor(CyberColors.green)
                } else if state.isCompleted {
                    Button {
                        if gameManager.claimAchievement(info) {
                            SynthSoundManager.shared.play(.cybComplete)
                            HapticsManager.notify(.success, enabled: gameManager.settings.hapticsEnabled)
                        }
                    } label: {
                        Text("领取 +\(info.rewardCredits)")
                            .font(.system(size: 12, weight: .black, design: .monospaced))
                            .foregroundColor(.black)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(Capsule().fill(CyberColors.yellow))
                            .shadow(color: CyberColors.yellow.opacity(0.7), radius: 8)
                    }
                } else {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("+\(info.rewardCredits)")
                            .font(.system(size: 13, weight: .bold, design: .monospaced))
                            .foregroundColor(CyberColors.yellow.opacity(0.7))
                        Text("CR")
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                            .foregroundColor(.white.opacity(0.45))
                    }
                }
            }
            .padding(14)
        }
    }
}
