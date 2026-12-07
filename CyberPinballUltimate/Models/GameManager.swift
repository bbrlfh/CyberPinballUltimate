import Foundation
import SwiftUI
import Combine

@MainActor
final class GameManager: ObservableObject {
    static let shared = GameManager()

    // MARK: - 持久化 Keys
    private enum Keys {
        static let credits = "cp_credits_v1"
        static let highScores = "cp_highScores_v1"
        static let unlockedSkins = "cp_unlockedSkins_v1"
        static let selectedSkin = "cp_selectedSkin_v1"
        static let unlockedThemes = "cp_unlockedThemes_v1"
        static let selectedTheme = "cp_selectedTheme_v1"
        static let upgradeLevels = "cp_upgradeLevels_v1"
        static let achievements = "cp_achievements_v1"
        static let portalCount = "cp_portalCount_v1"
        static let settings = "cp_settings_v1"
    }

    // MARK: - 发布状态
    @Published var credits: Int {
        didSet { save() }
    }
    @Published var highScores: [String: Int] {
        didSet { save() }
    }
    @Published var unlockedSkins: Set<BallSkin> {
        didSet { save() }
    }
    @Published var selectedSkin: BallSkin {
        didSet { save() }
    }
    @Published var unlockedThemes: Set<BackgroundTheme> {
        didSet { save() }
    }
    @Published var selectedTheme: BackgroundTheme {
        didSet { save() }
    }
    @Published var upgradeLevels: [HardwareUpgradeType: Int] {
        didSet { save() }
    }
    @Published var achievements: [AchievementID: AchievementState] {
        didSet { save() }
    }
    @Published var totalPortalWarps: Int {
        didSet { save() }
    }
    @Published var settings: GameSettings {
        didSet { save() }
    }

    private let defaults = UserDefaults.standard
    private var isInitializing = true

    private init() {
        self.credits = defaults.object(forKey: Keys.credits) as? Int ?? 500

        if let data = defaults.data(forKey: Keys.highScores),
           let decoded = try? JSONDecoder().decode([String: Int].self, from: data) {
            self.highScores = decoded
        } else {
            self.highScores = [:]
        }

        if let data = defaults.data(forKey: Keys.unlockedSkins),
           let decoded = try? JSONDecoder().decode([BallSkin].self, from: data) {
            var set = Set(decoded)
            set.insert(.cyberCore)
            self.unlockedSkins = set
        } else {
            self.unlockedSkins = [.cyberCore]
        }

        if let rawSkin = defaults.string(forKey: Keys.selectedSkin),
           let skin = BallSkin(rawValue: rawSkin) {
            self.selectedSkin = skin
        } else {
            self.selectedSkin = .cyberCore
        }

        if let data = defaults.data(forKey: Keys.unlockedThemes),
           let decoded = try? JSONDecoder().decode([BackgroundTheme].self, from: data) {
            var set = Set(decoded)
            set.insert(.nightCityGrid)
            self.unlockedThemes = set
        } else {
            self.unlockedThemes = [.nightCityGrid]
        }

        if let rawTheme = defaults.string(forKey: Keys.selectedTheme),
           let theme = BackgroundTheme(rawValue: rawTheme) {
            self.selectedTheme = theme
        } else {
            self.selectedTheme = .nightCityGrid
        }

        if let data = defaults.data(forKey: Keys.upgradeLevels),
           let decoded = try? JSONDecoder().decode([String: Int].self, from: data) {
            var map: [HardwareUpgradeType: Int] = [:]
            for type in HardwareUpgradeType.allCases {
                map[type] = max(1, min(3, decoded[type.rawValue] ?? 1))
            }
            self.upgradeLevels = map
        } else {
            self.upgradeLevels = Dictionary(uniqueKeysWithValues: HardwareUpgradeType.allCases.map { ($0, 1) })
        }

        if let data = defaults.data(forKey: Keys.achievements),
           let decoded = try? JSONDecoder().decode([AchievementState].self, from: data) {
            var map: [AchievementID: AchievementState] = [:]
            for item in decoded {
                map[item.id] = item
            }
            for id in AchievementID.allCases where map[id] == nil {
                map[id] = AchievementState(id: id, isCompleted: false, isClaimed: false)
            }
            self.achievements = map
        } else {
            self.achievements = Dictionary(uniqueKeysWithValues: AchievementID.allCases.map {
                ($0, AchievementState(id: $0, isCompleted: false, isClaimed: false))
            })
        }

        self.totalPortalWarps = defaults.integer(forKey: Keys.portalCount)

        if let data = defaults.data(forKey: Keys.settings),
           let decoded = try? JSONDecoder().decode(GameSettings.self, from: data) {
            self.settings = decoded
        } else {
            self.settings = GameSettings()
        }

        isInitializing = false
    }

    // MARK: - 持久化写入
    private func save() {
        guard !isInitializing else { return }
        defaults.set(credits, forKey: Keys.credits)
        defaults.set(selectedSkin.rawValue, forKey: Keys.selectedSkin)
        defaults.set(selectedTheme.rawValue, forKey: Keys.selectedTheme)
        defaults.set(totalPortalWarps, forKey: Keys.portalCount)

        if let hsData = try? JSONEncoder().encode(highScores) {
            defaults.set(hsData, forKey: Keys.highScores)
        }
        if let skinsData = try? JSONEncoder().encode(Array(unlockedSkins)) {
            defaults.set(skinsData, forKey: Keys.unlockedSkins)
        }
        if let themesData = try? JSONEncoder().encode(Array(unlockedThemes)) {
            defaults.set(themesData, forKey: Keys.unlockedThemes)
        }
        let rawUpgrades = Dictionary(uniqueKeysWithValues: upgradeLevels.map { ($0.key.rawValue, $0.value) })
        if let upData = try? JSONEncoder().encode(rawUpgrades) {
            defaults.set(upData, forKey: Keys.upgradeLevels)
        }
        if let achData = try? JSONEncoder().encode(Array(achievements.values)) {
            defaults.set(achData, forKey: Keys.achievements)
        }
        if let setData = try? JSONEncoder().encode(settings) {
            defaults.set(setData, forKey: Keys.settings)
        }
    }

    // MARK: - 皮肤与背景购买/装备
    func isSkinUnlocked(_ skin: BallSkin) -> Bool {
        unlockedSkins.contains(skin)
    }

    @discardableResult
    func purchaseOrSelectSkin(_ skin: BallSkin) -> Bool {
        if unlockedSkins.contains(skin) {
            selectedSkin = skin
            return true
        }
        guard credits >= skin.price else { return false }
        credits -= skin.price
        unlockedSkins.insert(skin)
        selectedSkin = skin
        return true
    }

    func isThemeUnlocked(_ theme: BackgroundTheme) -> Bool {
        unlockedThemes.contains(theme)
    }

    @discardableResult
    func purchaseOrSelectTheme(_ theme: BackgroundTheme) -> Bool {
        if unlockedThemes.contains(theme) {
            selectedTheme = theme
            return true
        }
        guard credits >= theme.price else { return false }
        credits -= theme.price
        unlockedThemes.insert(theme)
        selectedTheme = theme
        return true
    }

    // MARK: - 硬件升级
    func upgradeLevel(for type: HardwareUpgradeType) -> Int {
        upgradeLevels[type] ?? 1
    }

    var laserShieldDuration: TimeInterval {
        HardwareUpgradeType.laserShieldDuration.value(forLevel: upgradeLevel(for: .laserShieldDuration))
    }

    var overdriveChargeMultiplier: Double {
        HardwareUpgradeType.overdriveChargeRate.value(forLevel: upgradeLevel(for: .overdriveChargeRate))
    }

    var creditsBonusMultiplier: Double {
        HardwareUpgradeType.creditsMultiplier.value(forLevel: upgradeLevel(for: .creditsMultiplier))
    }

    @discardableResult
    func purchaseUpgrade(_ type: HardwareUpgradeType) -> Bool {
        let current = upgradeLevel(for: type)
        guard let cost = type.upgradeCost(fromCurrentLevel: current), credits >= cost else {
            return false
        }
        credits -= cost
        upgradeLevels[type] = current + 1
        return true
    }

    // MARK: - 分数与结算
    func highScore(for mode: GameMode) -> Int {
        highScores[mode.rawValue] ?? 0
    }

    struct RunResult {
        let mode: GameMode
        let score: Int
        let previousBest: Int
        let isNewHighScore: Bool
        let earnedCredits: Int
        let bossesDefeated: Int
    }

    func finalizeRun(mode: GameMode, score: Int, bossesDefeated: Int) -> RunResult {
        let prevBest = highScore(for: mode)
        let isNewBest = score > prevBest
        if isNewBest {
            highScores[mode.rawValue] = score
        }

        // 计算赛博点数奖励（基础分转化 + Boss 击杀奖金）* 硬件倍率
        let scoreCredits = Double(score) / 140.0
        let bossCredits = Double(bossesDefeated * 180)
        let rawTotal = max(15.0, scoreCredits + bossCredits)
        let finalCredits = Int((rawTotal * creditsBonusMultiplier).rounded())
        credits += finalCredits

        // 检查分数成就
        if score >= 10_000 {
            unlockAchievement(.score10k)
        }
        if score >= 50_000 {
            unlockAchievement(.score50k)
        }

        return RunResult(
            mode: mode,
            score: score,
            previousBest: prevBest,
            isNewHighScore: isNewBest,
            earnedCredits: finalCredits,
            bossesDefeated: bossesDefeated
        )
    }

    // MARK: - 成就系统
    func unlockAchievement(_ id: AchievementID) {
        guard var state = achievements[id], !state.isCompleted else { return }
        state.isCompleted = true
        achievements[id] = state
    }

    func recordPortalWarp() {
        totalPortalWarps += 1
        if totalPortalWarps >= 5 {
            unlockAchievement(.portalMaster)
        }
    }

    func claimAchievement(_ id: AchievementID) -> Bool {
        guard var state = achievements[id], state.isCompleted, !state.isClaimed else {
            return false
        }
        state.isClaimed = true
        achievements[id] = state
        credits += id.rewardCredits
        return true
    }

    var unclaimedAchievementCount: Int {
        achievements.values.filter { $0.isCompleted && !$0.isClaimed }.count
    }

    var orderedAchievements: [AchievementState] {
        AchievementID.allCases.compactMap { achievements[$0] }
    }
}
