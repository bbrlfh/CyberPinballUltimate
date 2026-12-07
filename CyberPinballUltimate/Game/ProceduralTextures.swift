import SpriteKit
import UIKit

/// 纯代码程序化纹理生成器（零外部图片依赖）
enum ProceduralTextures {
    private static let cache = NSCache<NSString, SKTexture>()

    static func radialGlow(color: UIColor, size: CGFloat = 64) -> SKTexture {
        let key = "glow_\(color.description)_\(Int(size))" as NSString
        if let tex = cache.object(forKey: key) { return tex }

        let renderer = UIGraphicsImageRenderer(size: CGSize(width: size, height: size))
        let img = renderer.image { ctx in
            let cg = ctx.cgContext
            let center = CGPoint(x: size / 2, y: size / 2)
            let colors = [
                UIColor.white.withAlphaComponent(0.95).cgColor,
                color.withAlphaComponent(0.65).cgColor,
                color.withAlphaComponent(0.15).cgColor,
                UIColor.clear.cgColor
            ] as CFArray
            let locations: [CGFloat] = [0.0, 0.25, 0.62, 1.0]
            if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: locations) {
                cg.drawRadialGradient(gradient, startCenter: center, startRadius: 0, endCenter: center, endRadius: size / 2, options: [])
            }
        }
        let tex = SKTexture(image: img)
        cache.setObject(tex, forKey: key)
        return tex
    }

    static func pixelSquare(color: UIColor, size: CGFloat = 16) -> SKTexture {
        let key = "pix_\(color.description)_\(Int(size))" as NSString
        if let tex = cache.object(forKey: key) { return tex }

        let renderer = UIGraphicsImageRenderer(size: CGSize(width: size, height: size))
        let img = renderer.image { ctx in
            color.setFill()
            ctx.fill(CGRect(x: 1, y: 1, width: size - 2, height: size - 2))
            UIColor.white.withAlphaComponent(0.75).setFill()
            ctx.fill(CGRect(x: size * 0.25, y: size * 0.25, width: size * 0.5, height: size * 0.5))
        }
        let tex = SKTexture(image: img)
        cache.setObject(tex, forKey: key)
        return tex
    }

    static func ballTexture(for skin: BallSkin, radius: CGFloat) -> SKTexture {
        let key = "ball_\(skin.rawValue)_\(Int(radius))" as NSString
        if let tex = cache.object(forKey: key) { return tex }

        let diameter = radius * 2
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: diameter, height: diameter))
        let img = renderer.image { ctx in
            let cg = ctx.cgContext
            let rect = CGRect(x: 0, y: 0, width: diameter, height: diameter)
            let center = CGPoint(x: radius, y: radius)
            cg.addEllipse(in: rect.insetBy(dx: 0.5, dy: 0.5))
            cg.clip()

            let c1 = UIColor(skin.primaryColor)
            let c2 = UIColor(skin.secondaryColor)

            let colors = [
                UIColor.white.cgColor,
                c1.cgColor,
                c2.cgColor,
                UIColor(red: 0.04, green: 0.05, blue: 0.1, alpha: 1.0).cgColor
            ] as CFArray
            let locs: [CGFloat] = [0.0, 0.35, 0.78, 1.0]
            if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: locs) {
                let highlightCenter = CGPoint(x: radius * 0.72, y: radius * 0.68)
                cg.drawRadialGradient(grad, startCenter: highlightCenter, startRadius: 0, endCenter: center, endRadius: radius, options: [.drawsAfterEndLocation])
            }

            // 皮肤专属纹理细节
            switch skin {
            case .cyberCore:
                cg.setStrokeColor(UIColor.white.withAlphaComponent(0.8).cgColor)
                cg.setLineWidth(1.5)
                cg.strokeEllipse(in: rect.insetBy(dx: 3, dy: 3))
            case .plasmaSpark:
                cg.setStrokeColor(UIColor.white.withAlphaComponent(0.85).cgColor)
                cg.setLineWidth(1.2)
                cg.move(to: CGPoint(x: 3, y: radius))
                cg.addLine(to: CGPoint(x: radius * 0.85, y: radius * 0.65))
                cg.addLine(to: CGPoint(x: radius * 1.2, y: radius * 1.3))
                cg.addLine(to: CGPoint(x: diameter - 3, y: radius * 0.9))
                cg.strokePath()
            case .matrixGlitch:
                UIColor.white.withAlphaComponent(0.75).setFill()
                cg.fill(CGRect(x: radius * 0.45, y: radius * 0.5, width: 4, height: 4))
                cg.fill(CGRect(x: radius * 1.15, y: radius * 0.95, width: 3.5, height: 3.5))
                cg.fill(CGRect(x: radius * 0.75, y: radius * 1.3, width: 4, height: 2.5))
            case .solarGold:
                cg.setStrokeColor(UIColor(red: 1, green: 0.96, blue: 0.6, alpha: 0.9).cgColor)
                cg.setLineWidth(1.6)
                cg.strokeEllipse(in: rect.insetBy(dx: 4.5, dy: 4.5))
            case .voidPhantom:
                UIColor(red: 0.08, green: 0.0, blue: 0.16, alpha: 0.95).setFill()
                cg.fillEllipse(in: rect.insetBy(dx: radius * 0.35, dy: radius * 0.35))
                cg.setStrokeColor(c1.withAlphaComponent(0.95).cgColor)
                cg.setLineWidth(1.8)
                cg.strokeEllipse(in: rect.insetBy(dx: 2, dy: 2))
            }
        }
        let tex = SKTexture(image: img)
        cache.setObject(tex, forKey: key)
        return tex
    }

    static func portalVortexTexture(size: CGFloat = 88, primary: UIColor, secondary: UIColor) -> SKTexture {
        let key = "vortex_\(Int(size))_\(primary.description)" as NSString
        if let tex = cache.object(forKey: key) { return tex }

        let renderer = UIGraphicsImageRenderer(size: CGSize(width: size, height: size))
        let img = renderer.image { ctx in
            let cg = ctx.cgContext
            let center = CGPoint(x: size / 2, y: size / 2)

            // 外部辉光
            let colors = [
                UIColor.white.withAlphaComponent(0.9).cgColor,
                primary.withAlphaComponent(0.7).cgColor,
                secondary.withAlphaComponent(0.35).cgColor,
                UIColor.clear.cgColor
            ] as CFArray
            if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 0.25, 0.6, 1.0]) {
                cg.drawRadialGradient(grad, startCenter: center, startRadius: 0, endCenter: center, endRadius: size / 2, options: [])
            }

            // 螺旋旋臂
            for arm in 0..<4 {
                let baseAngle = CGFloat(arm) * (.pi / 2.0)
                let path = UIBezierPath()
                for step in 0...28 {
                    let t = CGFloat(step) / 28.0
                    let r = t * (size * 0.44)
                    let theta = baseAngle + t * 2.6
                    let pt = CGPoint(x: center.x + cos(theta) * r, y: center.y + sin(theta) * r)
                    if step == 0 { path.move(to: pt) } else { path.addLine(to: pt) }
                }
                primary.withAlphaComponent(0.85).setStroke()
                path.lineWidth = 2.0
                path.stroke()
            }
        }
        let tex = SKTexture(image: img)
        cache.setObject(tex, forKey: key)
        return tex
    }

    static func scanlineOverlay(size: CGSize) -> SKTexture {
        let key = "scanline_\(Int(size.width))x\(Int(size.height))" as NSString
        if let tex = cache.object(forKey: key) { return tex }

        let renderer = UIGraphicsImageRenderer(size: size)
        let img = renderer.image { ctx in
            let cg = ctx.cgContext
            cg.setFillColor(UIColor.black.withAlphaComponent(0.16).cgColor)
            var y: CGFloat = 0
            while y < size.height {
                cg.fill(CGRect(x: 0, y: y, width: size.width, height: 1.5))
                y += 4.5
            }
        }
        let tex = SKTexture(image: img)
        cache.setObject(tex, forKey: key)
        return tex
    }

    static func citySilhouette(width: CGFloat, height: CGFloat) -> SKTexture {
        let key = "city_\(Int(width))x\(Int(height))" as NSString
        if let tex = cache.object(forKey: key) { return tex }

        let renderer = UIGraphicsImageRenderer(size: CGSize(width: width, height: height))
        let img = renderer.image { ctx in
            let cg = ctx.cgContext
            let buildingSpecs: [(x: CGFloat, w: CGFloat, h: CGFloat)] = [
                (0.00, 0.08, 0.45), (0.07, 0.09, 0.72), (0.15, 0.06, 0.52),
                (0.20, 0.11, 0.88), (0.30, 0.08, 0.60), (0.37, 0.07, 0.40),
                (0.43, 0.12, 0.94), (0.54, 0.07, 0.58), (0.60, 0.10, 0.78),
                (0.69, 0.08, 0.48), (0.76, 0.11, 0.84), (0.86, 0.08, 0.62),
                (0.93, 0.07, 0.44)
            ]

            for spec in buildingSpecs {
                let bx = spec.x * width
                let bw = spec.w * width
                let bh = spec.h * height
                let rect = CGRect(x: bx, y: height - bh, width: bw, height: bh)
                UIColor(red: 0.04, green: 0.03, blue: 0.11, alpha: 0.92).setFill()
                cg.fill(rect)

                // 霓虹楼顶边线
                UIColor(red: 0.0, green: 0.85, blue: 1.0, alpha: 0.35).setStroke()
                cg.setLineWidth(1.2)
                cg.stroke(rect)

                // 程序化窗户微光
                var wy = height - bh + 8
                while wy < height - 10 {
                    var wx = bx + 4
                    while wx < bx + bw - 6 {
                        let hash = Int(wx * 13 + wy * 7) % 5
                        if hash == 0 {
                            UIColor(red: 0.0, green: 0.95, blue: 1.0, alpha: 0.35).setFill()
                            cg.fill(CGRect(x: wx, y: wy, width: 3, height: 3))
                        } else if hash == 2 {
                            UIColor(red: 1.0, green: 0.2, blue: 0.7, alpha: 0.28).setFill()
                            cg.fill(CGRect(x: wx, y: wy, width: 3, height: 3))
                        }
                        wx += 7
                    }
                    wy += 9
                }
            }
        }
        let tex = SKTexture(image: img)
        cache.setObject(tex, forKey: key)
        return tex
    }
}
