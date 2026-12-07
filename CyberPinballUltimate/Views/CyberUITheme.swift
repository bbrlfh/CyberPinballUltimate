import SwiftUI

enum CyberColors {
    static let background = Color(red: 0.03, green: 0.025, blue: 0.09)
    static let panel = Color(red: 0.06, green: 0.07, blue: 0.16)
    static let cyan = Color(red: 0.0, green: 0.95, blue: 1.0)
    static let pink = Color(red: 1.0, green: 0.16, blue: 0.68)
    static let purple = Color(red: 0.62, green: 0.24, blue: 1.0)
    static let yellow = Color(red: 1.0, green: 0.82, blue: 0.14)
    static let green = Color(red: 0.18, green: 1.0, blue: 0.45)
}

/// 赛博故障风霓虹标题
struct GlitchTitleText: View {
    let title: String
    let fontSize: CGFloat
    @State private var glitchOffset: CGFloat = 0

    var body: some View {
        ZStack {
            Text(title)
                .font(.system(size: fontSize, weight: .black, design: .monospaced))
                .foregroundColor(CyberColors.pink.opacity(0.78))
                .offset(x: -glitchOffset, y: glitchOffset * 0.4)

            Text(title)
                .font(.system(size: fontSize, weight: .black, design: .monospaced))
                .foregroundColor(CyberColors.cyan.opacity(0.82))
                .offset(x: glitchOffset, y: -glitchOffset * 0.3)

            Text(title)
                .font(.system(size: fontSize, weight: .black, design: .monospaced))
                .foregroundStyle(
                    LinearGradient(
                        colors: [.white, CyberColors.cyan, .white],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .shadow(color: CyberColors.cyan.opacity(0.8), radius: 10)
        }
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 2_300_000_000)
                withAnimation(.linear(duration: 0.05)) { glitchOffset = 3.2 }
                try? await Task.sleep(nanoseconds: 65_000_000)
                withAnimation(.linear(duration: 0.05)) { glitchOffset = -2.4 }
                try? await Task.sleep(nanoseconds: 60_000_000)
                withAnimation(.linear(duration: 0.06)) { glitchOffset = 0 }
            }
        }
    }
}

/// 毛玻璃霓虹边框卡片
struct CyberGlassCard<Content: View>: View {
    var borderColor: Color = CyberColors.cyan
    var cornerRadius: CGFloat = 16
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(CyberColors.panel.opacity(0.76))
                    .background(
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .fill(.ultraThinMaterial)
                            .opacity(0.35)
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(
                        LinearGradient(
                            colors: [borderColor.opacity(0.95), borderColor.opacity(0.28), borderColor.opacity(0.85)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1.4
                    )
            )
            .shadow(color: borderColor.opacity(0.22), radius: 12, x: 0, y: 4)
    }
}

/// 赛博点数徽章
struct CreditsBadge: View {
    let credits: Int

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "hexagon.fill")
                .font(.caption.bold())
                .foregroundColor(CyberColors.yellow)
            Text("\(credits)")
                .font(.system(.subheadline, design: .monospaced).bold())
                .foregroundColor(.white)
            Text("CR")
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .foregroundColor(CyberColors.yellow)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(
            Capsule()
                .fill(CyberColors.panel.opacity(0.88))
                .overlay(Capsule().stroke(CyberColors.yellow.opacity(0.75), lineWidth: 1.2))
        )
    }
}

/// 主菜单与子页面动态背景网格
struct AnimatedCyberBackdrop: View {
    var accent: Color = CyberColors.cyan

    var body: some View {
        TimelineView(.animation) { timeline in
            Canvas { context, size in
                let t = timeline.date.timeIntervalSinceReferenceDate
                // 渐变底色
                let bgRect = CGRect(origin: .zero, size: size)
                context.fill(
                    Path(bgRect),
                    with: .linearGradient(
                        Gradient(colors: [
                            Color(red: 0.02, green: 0.015, blue: 0.08),
                            Color(red: 0.05, green: 0.02, blue: 0.14),
                            Color(red: 0.02, green: 0.015, blue: 0.07)
                        ]),
                        startPoint: .zero,
                        endPoint: CGPoint(x: 0, y: size.height)
                    )
                )

                // 透视斜线
                let horizonY = size.height * 0.42
                let centerX = size.width * 0.5
                var vPath = Path()
                for i in -8...8 {
                    vPath.move(to: CGPoint(x: centerX + CGFloat(i) * 18, y: horizonY))
                    vPath.addLine(to: CGPoint(x: centerX + CGFloat(i) * 84, y: size.height))
                }
                context.stroke(vPath, with: .color(accent.opacity(0.16)), lineWidth: 1)

                // 滚动水平线
                let phase = t.truncatingRemainder(dividingBy: 1.2) / 1.2
                var hPath = Path()
                for i in 0..<10 {
                    let frac = (CGFloat(i) + CGFloat(phase)) / 10.0
                    let y = horizonY + pow(frac, 1.9) * (size.height - horizonY)
                    hPath.move(to: CGPoint(x: 0, y: y))
                    hPath.addLine(to: CGPoint(x: size.width, y: y))
                }
                context.stroke(hPath, with: .color(CyberColors.pink.opacity(0.18)), lineWidth: 1)

                // 扫描线
                var scanPath = Path()
                var sy: CGFloat = 0
                while sy < size.height {
                    scanPath.move(to: CGPoint(x: 0, y: sy))
                    scanPath.addLine(to: CGPoint(x: size.width, y: sy))
                    sy += 4
                }
                context.stroke(scanPath, with: .color(.black.opacity(0.22)), lineWidth: 1)
            }
        }
        .ignoresSafeArea()
    }
}
