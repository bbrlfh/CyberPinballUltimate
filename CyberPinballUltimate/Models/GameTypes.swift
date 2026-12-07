import Foundation
import SwiftUI

// MARK: - 游戏模式
enum GameMode: String, CaseIterable, Codable, Identifiable {
    case classic = "classic"
    case timeAttack = "timeAttack"
    case bossRaid = "bossRaid"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .classic: return "经典模式"
        case .timeAttack: return "限时狂飙"
        case .bossRaid: return "BOSS 攻坚战"
        }
    }

    var subtitle: String {
        switch self {
        case .classic: return "CLASSIC ARCADE"
        case .timeAttack: return "TIME ATTACK · 120S"
        case .bossRaid: return "BOSS RAID · HOLOGRAM AI"
        }
    }

    var description: String {
        switch self {
        case .classic:
            return "3 颗弹珠传统街机规则。点亮 C-Y-B 倍率通道、击倒骇客靶板、充能过载多球，冲击霓虹排行榜。"
        case .timeAttack:
            return "120 秒极速狂飙，无限弹珠投入！掉落不会结束游戏，但会扣除 5 秒倒计时并重置当前连击。"
        case .bossRaid:
            return "台面顶部镇守全息 AI Boss。撞击靶板与轨道削减护盾，破盾后直击核心！每 25 秒释放 EMP 故障干扰。"
        }
    }

    var accentColor: Color {
        switch self {
        case .classic: return Color(red: 0.0, green: 0.95, blue: 1.0)
        case .timeAttack: return Color(red: 1.0, green: 0.78, blue: 0.0)
        case .bossRaid: return Color(red: 1.0, green: 0.16, blue: 0.55)
        }
    }

    var iconName: String {
        switch self {
        case .classic: return "sparkles"
        case .timeAttack: return "timer"
        case .bossRaid: return "cpu.fill"
        }
    }
}

// MARK: - 弹珠皮肤
enum BallSkin: String, CaseIterable, Codable, Identifiable {
    case cyberCore = "cyberCore"
    case plasmaSpark = "plasmaSpark"
    case matrixGlitch = "matrixGlitch"
    case solarGold = "solarGold"
    case voidPhantom = "voidPhantom"

    var id: String { rawValue }

    var name: String {
        switch self {
        case .cyberCore: return "电光核心"
        case .plasmaSpark: return "等离子体"
        case .matrixGlitch: return "矩阵故障"
        case .solarGold: return "烈日流金"
        case .voidPhantom: return "虚空幻影"
        }
    }

    var englishName: String {
        switch self {
        case .cyberCore: return "CYBER CORE"
        case .plasmaSpark: return "PLASMA SPARK"
        case .matrixGlitch: return "MATRIX GLITCH"
        case .solarGold: return "SOLAR GOLD"
        case .voidPhantom: return "VOID PHANTOM"
        }
    }

    var description: String {
        switch self {
        case .cyberCore: return "标准赛博青色高能光带，附带稳定离子尾迹。"
        case .plasmaSpark: return "高压洋红电弧缠绕核心，释放高频电火花。"
        case .matrixGlitch: return "荧光绿二进制像素块拖尾，故障美学溢流。"
        case .solarGold: return "耀眼金色星尘核心，高速运转如微型恒星。"
        case .voidPhantom: return "深紫暗物质核心，在台面留下幽灵残影。"
        }
    }

    var price: Int {
        switch self {
        case .cyberCore: return 0
        case .plasmaSpark: return 450
        case .matrixGlitch: return 800
        case .solarGold: return 1200
        case .voidPhantom: return 1800
        }
    }

    var primaryColor: Color {
        switch self {
        case .cyberCore: return Color(red: 0.0, green: 0.96, blue: 1.0)
        case .plasmaSpark: return Color(red: 1.0, green: 0.12, blue: 0.72)
        case .matrixGlitch: return Color(red: 0.18, green: 1.0, blue: 0.36)
        case .solarGold: return Color(red: 1.0, green: 0.82, blue: 0.15)
        case .voidPhantom: return Color(red: 0.62, green: 0.25, blue: 1.0)
        }
    }

    var secondaryColor: Color {
        switch self {
        case .cyberCore: return Color(red: 0.2, green: 0.55, blue: 1.0)
        case .plasmaSpark: return Color(red: 0.65, green: 0.1, blue: 1.0)
        case .matrixGlitch: return Color(red: 0.0, green: 0.65, blue: 0.35)
        case .solarGold: return Color(red: 1.0, green: 0.42, blue: 0.05)
        case .voidPhantom: return Color(red: 0.22, green: 0.05, blue: 0.48)
        }
    }
}

// MARK: - 动态背景主题
enum BackgroundTheme: String, CaseIterable, Codable, Identifiable {
    case nightCityGrid = "nightCityGrid"
    case dataRain = "dataRain"
    case pulseNebula = "pulseNebula"

    var id: String { rawValue }

    var name: String {
        switch self {
        case .nightCityGrid: return "夜之城透视网格"
        case .dataRain: return "数据暴雨"
        case .pulseNebula: return "脉冲星云"
        }
    }

    var englishName: String {
        switch self {
        case .nightCityGrid: return "NIGHT CITY GRID"
        case .dataRain: return "DATA STORM"
        case .pulseNebula: return "PULSE NEBULA"
        }
    }

    var description: String {
        switch self {
        case .nightCityGrid: return "无限滚动的霓虹透视网格、远景赛博摩天楼剪影与 CRT 扫描线。"
        case .dataRain: return "赛博矩阵空间中倾泻而下的荧光二进制代码瀑布流。"
        case .pulseNebula: return "深空暗物质背景，每次猛烈撞击都会激起扩散的同心圆能量波纹。"
        }
    }

    var price: Int {
        switch self {
        case .nightCityGrid: return 0
        case .dataRain: return 650
        case .pulseNebula: return 1100
        }
    }

    var previewColors: [Color] {
        switch self {
        case .nightCityGrid:
            return [Color(red: 0.05, green: 0.03, blue: 0.15), Color(red: 0.0, green: 0.85, blue: 1.0), Color(red: 1.0, green: 0.15, blue: 0.65)]
        case .dataRain:
            return [Color(red: 0.01, green: 0.08, blue: 0.04), Color(red: 0.15, green: 1.0, blue: 0.4), Color(red: 0.0, green: 0.55, blue: 0.3)]
        case .pulseNebula:
            return [Color(red: 0.06, green: 0.02, blue: 0.14), Color(red: 0.65, green: 0.25, blue: 1.0), Color(red: 0.0, green: 0.9, blue: 0.95)]
        }
    }
}

// MARK: - 硬件永久升级 (每项 3 级：Lv.1 基础 -> Lv.2 -> Lv.3)
enum HardwareUpgradeType: String, CaseIterable, Codable, Identifiable {
    case laserShieldDuration = "laserShieldDuration"
    case overdriveChargeRate = "overdriveChargeRate"
    case creditsMultiplier = "creditsMultiplier"

    var id: String { rawValue }

    var name: String {
        switch self {
        case .laserShieldDuration: return "开局激光护盾"
        case .overdriveChargeRate: return "过载充能效率"
        case .creditsMultiplier: return "赛博点数增幅"
        }
    }

    var iconName: String {
        switch self {
        case .laserShieldDuration: return "shield.lefthalf.filled"
        case .overdriveChargeRate: return "bolt.batteryblock.fill"
        case .creditsMultiplier: return "creditcard.and.123"
        }
    }

    var description: String {
        switch self {
        case .laserShieldDuration: return "延长每颗弹珠开局时的底部激光救球护盾持续时间。"
        case .overdriveChargeRate: return "提升击倒靶板与核心机关对 CYBER OVERDRIVE 多球槽的充能速度。"
        case .creditsMultiplier: return "按比例放大每局结算及击败 Boss 获得的赛博点数收益。"
        }
    }

    /// 每级效果文本（索引 0=Lv1, 1=Lv2, 2=Lv3）
    var tierLabels: [String] {
        switch self {
        case .laserShieldDuration: return ["10秒", "14秒", "18秒"]
        case .overdriveChargeRate: return ["+0%", "+25%", "+50%"]
        case .creditsMultiplier: return ["x1.0", "x1.3", "x1.6"]
        }
    }

    /// 升至下一级的价格（Lv1->Lv2, Lv2->Lv3）
    func upgradeCost(fromCurrentLevel level: Int) -> Int? {
        switch (self, level) {
        case (.laserShieldDuration, 1): return 400
        case (.laserShieldDuration, 2): return 950
        case (.overdriveChargeRate, 1): return 500
        case (.overdriveChargeRate, 2): return 1100
        case (.creditsMultiplier, 1): return 600
        case (.creditsMultiplier, 2): return 1400
        default: return nil
        }
    }

    func value(forLevel level: Int) -> Double {
        let clamped = max(1, min(3, level))
        switch self {
        case .laserShieldDuration:
            return [10.0, 14.0, 18.0][clamped - 1]
        case .overdriveChargeRate:
            return [1.0, 1.25, 1.50][clamped - 1]
        case .creditsMultiplier:
            return [1.0, 1.3, 1.6][clamped - 1]
        }
    }
}

// MARK: - 任务成就系统
enum AchievementID: String, CaseIterable, Codable, Identifiable {
    case firstMultiball = "firstMultiball"
    case score10k = "score10k"
    case score50k = "score50k"
    case firstBossKill = "firstBossKill"
    case portalMaster = "portalMaster"
    case kickbackSave = "kickbackSave"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .firstMultiball: return "量子过载"
        case .score10k: return "霓虹新星"
        case .score50k: return "赛博传奇"
        case .firstBossKill: return "AI 终结者"
        case .portalMaster: return "虫洞漫游者"
        case .kickbackSave: return "激光绝地反击"
        }
    }

    var description: String {
        switch self {
        case .firstMultiball: return "首次触发 CYBER OVERDRIVE 多球狂暴模式"
        case .score10k: return "任意模式单局得分突破 10,000 分"
        case .score50k: return "任意模式单局得分突破 50,000 分"
        case .firstBossKill: return "在 Boss 攻坚战中击败首个全息 AI Boss"
        case .portalMaster: return "累计完成 5 次量子虫洞传送"
        case .kickbackSave: return "使用左侧激光反推器成功挽救 1 次出界弹珠"
        }
    }

    var rewardCredits: Int {
        switch self {
        case .firstMultiball: return 250
        case .score10k: return 300
        case .score50k: return 800
        case .firstBossKill: return 600
        case .portalMaster: return 350
        case .kickbackSave: return 300
        }
    }

    var iconName: String {
        switch self {
        case .firstMultiball: return "flame.fill"
        case .score10k: return "star.fill"
        case .score50k: return "crown.fill"
        case .firstBossKill: return "cpu.fill"
        case .portalMaster: return "hurricane"
        case .kickbackSave: return "laser.burst"
        }
    }
}

struct AchievementState: Codable, Identifiable {
    let id: AchievementID
    var isCompleted: Bool
    var isClaimed: Bool
}

// MARK: - 游戏设置
struct GameSettings: Codable {
    var soundEnabled: Bool = true
    var hapticsEnabled: Bool = true
    var nudgeTouchEnabled: Bool = true
    var motionNudgeEnabled: Bool = true
}

// MARK: - 游戏内 HUD 实时状态
struct PinballHUDState {
    var score: Int = 0
    var multiplier: Int = 1
    var comboCount: Int = 0
    var ballsRemaining: Int = 3
    var activeBallCount: Int = 1
    var timeRemaining: TimeInterval = 120.0
    var overdriveProgress: Double = 0.0
    var isOverdriveActive: Bool = false
    var overdriveTimeRemaining: Double = 0.0
    var ballSaveTimeRemaining: Double = 0.0
    var kickbackCharged: Bool = true
    var nudgeWarnings: Int = 0
    var isTilted: Bool = false
    var isBallInLauncher: Bool = true
    var plungerCharge: Double = 0.0

    // Boss Raid 专属
    var bossStage: Int = 1
    var bossHP: Double = 100
    var bossMaxHP: Double = 100
    var bossShield: Double = 100
    var bossMaxShield: Double = 100
    var empCountdown: Double = 25.0
    var isEMPActive: Bool = false

    // 炫酷中央弹窗
    var bannerText: String? = nil
    var bannerSubtext: String? = nil
    var bannerColor: Color = .cyan
    var bannerID: UUID = UUID()

    // 结算状态
    var isGameOver: Bool = false
    var bossesDefeatedThisRun: Int = 0
    var multiballsTriggeredThisRun: Int = 0
}
