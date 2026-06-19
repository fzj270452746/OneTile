//
//  Level.swift
//  OneTile
//
//  关卡数据模型 + 关卡管理器（加载、进度、连胜、提示额度、每日谜题、成绩持久化）。
//

import Foundation

/// 单个谜题关卡。字段与 levels.json 一致。
struct Level: Codable {
    let id: Int
    let hand14: [Int]
    let correctDiscard: Int
    let waitTiles: [Int]
    let difficulty: Int
}

/// levels.json 的根结构。
private struct LevelFile: Codable {
    let version: Int
    let levels: [Level]
}

/// 全局唯一的关卡管理器。
final class LevelManager {

    static let shared = LevelManager()

    /// 全部关卡（来自 bundle 的 levels.json）。
    private(set) var levels: [Level] = []

    // MARK: - UserDefaults 键

    private enum Key {
        static let currentIndex = "ot.currentIndex"
        static let streak = "ot.streak"
        static let bestStreak = "ot.bestStreak"
        static let totalCorrect = "ot.totalCorrect"
        static let bestTimePrefix = "ot.bestTime."     // 后接关卡 id
        static let hintCreditUsed = "ot.hintCreditUsed"
        static let dailyDate = "ot.dailyDate"
        static let dailyStreak = "ot.dailyStreak"
        static let recentTimes = "ot.recentTimes"
        static let completedIds = "ot.completedIds"
    }

    private let defaults = UserDefaults.standard

    private init() {
        loadLevels()
    }

    // MARK: - 加载

    private func loadLevels() {
        guard let url = Bundle.main.url(forResource: "levels", withExtension: "json") else {
            print("[LevelManager] levels.json 未找到于 bundle")
            return
        }
        do {
            let data = try Data(contentsOf: url)
            let file = try JSONDecoder().decode(LevelFile.self, from: data)
            levels = file.levels
//            print("[LevelManager] 已加载 \(levels.count) 个关卡")
        } catch {
//            print("[LevelManager] 解析 levels.json 失败: \(error)")
        }
    }

    // MARK: - 当前关卡进度

    var currentIndex: Int {
        get { defaults.integer(forKey: Key.currentIndex) }
        set { defaults.set(newValue, forKey: Key.currentIndex) }
    }

    /// 当前应展示的关卡（带边界保护）。
    func currentLevel() -> Level? {
        guard !levels.isEmpty else { return nil }
        let idx = max(0, min(currentIndex, levels.count - 1))
        return levels[idx]
    }

    /// 进入下一关（循环）。
    func advance() {
        guard !levels.isEmpty else { return }
        currentIndex = (currentIndex + 1) % levels.count
    }

    // MARK: - 连胜 / 统计

    var streak: Int {
        get { defaults.integer(forKey: Key.streak) }
        set { defaults.set(newValue, forKey: Key.streak) }
    }

    var bestStreak: Int {
        get { defaults.integer(forKey: Key.bestStreak) }
        set { defaults.set(newValue, forKey: Key.bestStreak) }
    }

    var totalCorrect: Int {
        get { defaults.integer(forKey: Key.totalCorrect) }
        set { defaults.set(newValue, forKey: Key.totalCorrect) }
    }

    /// 记录一次正确。
    func registerCorrect() {
        streak += 1
        if streak > bestStreak {
            bestStreak = streak
        }
        totalCorrect += 1
    }

    /// 记录一次错误（连胜清零）。
    func registerWrong() {
        streak = 0
    }

    // MARK: - 提示额度

    /// 已使用的提示次数。
    private var hintCreditUsed: Int {
        get { defaults.integer(forKey: Key.hintCreditUsed) }
        set { defaults.set(newValue, forKey: Key.hintCreditUsed) }
    }

    /// 已赚取的提示总数：每答对 3 题 +1，初始送 1。
    private var hintCreditEarned: Int {
        return totalCorrect / 3 + 1
    }

    /// 当前剩余提示次数。
    var hintCreditsRemaining: Int {
        return max(0, hintCreditEarned - hintCreditUsed)
    }

    /// 消耗一次提示；成功返回 true。
    func consumeHint() -> Bool {
        if hintCreditsRemaining > 0 {
            hintCreditUsed += 1
            return true
        }
        return false
    }

    // MARK: - 成绩（用时）

    /// 关卡最佳用时（毫秒）；无记录返回 nil。
    func bestTime(levelId: Int) -> Int? {
        let key = Key.bestTimePrefix + String(levelId)
        if defaults.object(forKey: key) == nil {
            return nil
        }
        return defaults.integer(forKey: key)
    }

    /// 记录一次用时，仅当刷新最佳时写入。
    func recordTime(levelId: Int, ms: Int) {
        let key = Key.bestTimePrefix + String(levelId)
        if let existing = bestTime(levelId: levelId) {
            if ms < existing {
                defaults.set(ms, forKey: key)
            }
        } else {
            defaults.set(ms, forKey: key)
        }
        appendRecentTime(ms)
    }

    private func appendRecentTime(_ ms: Int) {
        var arr = defaults.array(forKey: Key.recentTimes) as? [Int] ?? []
        arr.append(ms)
        if arr.count > 20 {
            arr.removeFirst(arr.count - 20)
        }
        defaults.set(arr, forKey: Key.recentTimes)
    }

    /// 最近若干次平均用时（毫秒）；无记录返回 nil。
    func recentAverageMs() -> Int? {
        let arr = defaults.array(forKey: Key.recentTimes) as? [Int] ?? []
        guard !arr.isEmpty else { return nil }
        let sum = arr.reduce(0, +)
        return sum / arr.count
    }

    /// 最快三次用时（升序）。
    func fastestThree() -> [Int] {
        let arr = defaults.array(forKey: Key.recentTimes) as? [Int] ?? []
        return Array(arr.sorted().prefix(3))
    }

    // MARK: - 每日谜题

    /// 根据日期确定性地选一个 3 星关卡作为“每日谜题”。
    func dailyLevel(for date: Date) -> Level? {
        let hardOnes = levels.filter { $0.difficulty == 3 }
        let pool = hardOnes.isEmpty ? levels : hardOnes
        guard !pool.isEmpty else { return nil }

        let seed = dateSeed(date)
        let idx = seed % pool.count
        return pool[idx]
    }

    /// 把日期转成一个稳定整数种子（yyyyMMdd）。
    private func dateSeed(_ date: Date) -> Int {
        let cal = Calendar(identifier: .gregorian)
        let comps = cal.dateComponents([.year, .month, .day], from: date)
        let y = comps.year ?? 2026
        let m = comps.month ?? 1
        let d = comps.day ?? 1
        return y * 10000 + m * 100 + d
    }

    /// 今日是否已完成每日谜题。
    var dailyCompletedToday: Bool {
        let stored = defaults.integer(forKey: Key.dailyDate)
        return stored == dateSeed(Date())
    }

    var dailyStreak: Int {
        get { defaults.integer(forKey: Key.dailyStreak) }
        set { defaults.set(newValue, forKey: Key.dailyStreak) }
    }

    /// 标记今日每日谜题完成（并维护每日连胜）。
    func markDailyCompleted() {
        let today = dateSeed(Date())
        let last = defaults.integer(forKey: Key.dailyDate)
        if last == today {
            return   // 已记
        }

        // 判断是否连续（昨天完成 → 连胜 +1，否则重置为 1）。
        let cal = Calendar(identifier: .gregorian)
        if let yesterday = cal.date(byAdding: .day, value: -1, to: Date()) {
            if last == dateSeed(yesterday) {
                dailyStreak += 1
            } else {
                dailyStreak = 1
            }
        } else {
            dailyStreak = 1
        }
        defaults.set(today, forKey: Key.dailyDate)
    }

    // MARK: - 按索引取关 / 选关支持

    /// 关卡总数。
    var levelCount: Int { levels.count }

    /// 取第 index 关（越界返回 nil）。
    func level(at index: Int) -> Level? {
        guard index >= 0 && index < levels.count else { return nil }
        return levels[index]
    }

    /// 把“当前进度”设到某一关（用于从选关页进入后保持推进位置）。
    func setCurrentIndex(_ index: Int) {
        guard !levels.isEmpty else { return }
        currentIndex = max(0, min(index, levels.count - 1))
    }

    // MARK: - 完成记录

    /// 已通关的关卡 id 集合。
    private var completedIds: Set<Int> {
        get {
            let arr = defaults.array(forKey: Key.completedIds) as? [Int] ?? []
            return Set(arr)
        }
        set {
            defaults.set(Array(newValue), forKey: Key.completedIds)
        }
    }

    /// 已通关数量。
    var completedCount: Int { completedIds.count }

    /// 某关是否已通关。
    func isCompleted(levelId: Int) -> Bool {
        completedIds.contains(levelId)
    }

    /// 标记某关已通关。
    func markCompleted(levelId: Int) {
        var set = completedIds
        set.insert(levelId)
        completedIds = set
    }

    // MARK: - 重置

    /// 清空全部进度与统计（设置页“重置”用）。
    func resetAllProgress() {
        let keys = [Key.currentIndex, Key.streak, Key.bestStreak, Key.totalCorrect,
                    Key.hintCreditUsed, Key.dailyDate, Key.dailyStreak,
                    Key.recentTimes, Key.completedIds]
        for k in keys { defaults.removeObject(forKey: k) }
        // 逐关最佳用时。
        for lv in levels {
            defaults.removeObject(forKey: Key.bestTimePrefix + String(lv.id))
        }
    }
}
