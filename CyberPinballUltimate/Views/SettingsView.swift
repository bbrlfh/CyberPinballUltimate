import SwiftUI

struct SettingsView: View {
    @ObservedObject var gameManager: GameManager
    let onClose: () -> Void

    var body: some View {
        ZStack {
            AnimatedCyberBackdrop(accent: CyberColors.pink)

            VStack(spacing: 16) {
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
                        .foregroundColor(CyberColors.pink)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(Capsule().fill(CyberColors.panel.opacity(0.85)))
                        .overlay(Capsule().stroke(CyberColors.pink.opacity(0.6), lineWidth: 1))
                    }

                    Spacer()

                    Text("SYSTEM SETTINGS")
                        .font(.system(size: 16, weight: .black, design: .monospaced))
                        .foregroundColor(.white)

                    Spacer()
                    Color.clear.frame(width: 72, height: 1)
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)

                VStack(spacing: 14) {
                    settingToggleRow(
                        title: "程序化赛博音效",
                        subtitle: "AVAudioEngine 实时合成电子音",
                        icon: "waveform.path.ecg",
                        color: CyberColors.cyan,
                        isOn: Binding(
                            get: { gameManager.settings.soundEnabled },
                            set: { newVal in
                                gameManager.settings.soundEnabled = newVal
                                SynthSoundManager.shared.isSoundEnabled = newVal
                                if newVal { SynthSoundManager.shared.play(.uiTap) }
                            }
                        )
                    )

                    settingToggleRow(
                        title: "触觉震动反馈",
                        subtitle: "挡板击球与碰撞器震动回馈",
                        icon: "iphone.radiowaves.left.and.right",
                        color: CyberColors.pink,
                        isOn: $gameManager.settings.hapticsEnabled
                    )

                    settingToggleRow(
                        title: "触屏晃台 (Touch Nudge)",
                        subtitle: "轻触屏幕中上部左右施加横向救球推力",
                        icon: "hand.tap.fill",
                        color: CyberColors.yellow,
                        isOn: $gameManager.settings.nudgeTouchEnabled
                    )

                    settingToggleRow(
                        title: "物理摇晃晃台 (CoreMotion)",
                        subtitle: "轻晃真机触发推力，连续 3 次将触发 TILT",
                        icon: "gyroscope",
                        color: CyberColors.green,
                        isOn: $gameManager.settings.motionNudgeEnabled
                    )
                }
                .padding(.horizontal, 16)

                CyberGlassCard(borderColor: CyberColors.cyan.opacity(0.5), cornerRadius: 16) {
                    VStack(alignment: .leading, spacing: 8) {
                        Label("操作说明 // CONTROLS", systemImage: "gamecontroller.fill")
                            .font(.system(size: 13, weight: .bold, design: .monospaced))
                            .foregroundColor(CyberColors.cyan)
                        Text("• 屏幕下半部左/右区域：控制左右能量挡板（支持多点同时按住）\n• 右侧发球蓄力条：长按蓄力，松开发射弹珠\n• 屏幕中上部左/右区域或轻晃手机：Nudge 救球（3 次警告触发 TILT）")
                            .font(.system(size: 12))
                            .foregroundColor(.white.opacity(0.8))
                            .lineSpacing(4)
                    }
                    .padding(14)
                }
                .padding(.horizontal, 16)

                Spacer()
            }
        }
    }

    private func settingToggleRow(
        title: String,
        subtitle: String,
        icon: String,
        color: Color,
        isOn: Binding<Bool>
    ) -> some View {
        CyberGlassCard(borderColor: color.opacity(0.75), cornerRadius: 14) {
            Toggle(isOn: isOn) {
                HStack(spacing: 12) {
                    Image(systemName: icon)
                        .font(.title3)
                        .foregroundColor(color)
                        .frame(width: 36, height: 36)
                        .background(color.opacity(0.16))
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title)
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(.white)
                        Text(subtitle)
                            .font(.system(size: 11))
                            .foregroundColor(.white.opacity(0.7))
                    }
                }
            }
            .tint(color)
            .padding(14)
        }
    }
}
