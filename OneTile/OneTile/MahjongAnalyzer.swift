//
//  MahjongAnalyzer.swift
//  OneTile
//
//  听牌（tenpai）与和牌（win）判定。
//
//  采用经典的“计数数组 + 回溯拆解”法：
//    - 标准型：4 个面子（顺子/刻子）+ 1 对雀头。
//    - 七对子：7 个不同的对子。
//  本实现刻意写成清晰的过程式步骤，便于逐步核对，
//  不追求把多步合并成一行的“聪明写法”。
//

import Foundation

struct MahjongAnalyzer {

    // MARK: - 对外接口

    /// 判定 13 张手牌是否听牌，并返回所有能和的牌（0...33）。
    /// - Parameter hand13: 长度应为 13 的编码数组。
    /// - Returns: isTenpai 是否听牌；waits 所有可和的牌编码集合。
    static func tenpai(hand13: [Int]) -> (isTenpai: Bool, waits: Set<Int>) {
        var waits = Set<Int>()

        // 逐一尝试摸进每一种牌，看是否能和。
        var drawValue = 0
        while drawValue < Tile.count {
            var trial = hand13
            trial.append(drawValue)
            if canWin(hand14: trial) {
                waits.insert(drawValue)
            }
            drawValue += 1
        }

        let isTenpai = !waits.isEmpty
        return (isTenpai, waits)
    }

    /// 判定 14 张牌是否构成和牌。
    static func canWin(hand14: [Int]) -> Bool {
        guard hand14.count == 14 else {
            return false
        }
        let counts = toCounts(hand14)

        // 任一成立即为和牌。
        if isSevenPairs(counts) {
            return true
        }
        if isCompleteStandard(counts) {
            return true
        }
        return false
    }

    /// 把编码数组转成长度 34 的计数数组。
    static func toCounts(_ tiles: [Int]) -> [Int] {
        var counts = [Int](repeating: 0, count: Tile.count)
        for t in tiles {
            if t >= 0 && t < Tile.count {
                counts[t] += 1
            }
        }
        return counts
    }

    // MARK: - 七对子

    /// 七对子：恰好 7 种牌、每种 2 张。
    private static func isSevenPairs(_ counts: [Int]) -> Bool {
        var pairKinds = 0
        var index = 0
        while index < Tile.count {
            let c = counts[index]
            if c == 0 {
                // 跳过
            } else if c == 2 {
                pairKinds += 1
            } else {
                // 出现 1/3/4 张，七对子不成立。
                return false
            }
            index += 1
        }
        return pairKinds == 7
    }

    // MARK: - 标准型（4 面子 + 1 雀头）

    /// 标准型判定：枚举雀头，再看剩余能否全拆成面子。
    private static func isCompleteStandard(_ counts: [Int]) -> Bool {
        var working = counts

        // 依次把每一种牌当作雀头试拆。
        var pairCandidate = 0
        while pairCandidate < Tile.count {
            if working[pairCandidate] >= 2 {
                working[pairCandidate] -= 2
                if canFormMelds(&working) {
                    working[pairCandidate] += 2
                    return true
                }
                working[pairCandidate] += 2
            }
            pairCandidate += 1
        }
        return false
    }

    /// 判断给定计数数组能否被完全拆分为若干面子（顺子或刻子）。
    /// 递归：每次处理“当前最小的、还有剩余的牌”。
    /// 注意：counts 以 inout 传入，函数返回前会还原所有改动。
    private static func canFormMelds(_ counts: inout [Int]) -> Bool {
        // 找到第一种仍有剩余的牌。
        var first = -1
        var i = 0
        while i < Tile.count {
            if counts[i] > 0 {
                first = i
                break
            }
            i += 1
        }

        // 没有剩余牌 → 全部拆解成功。
        if first == -1 {
            return true
        }

        // 尝试 1：以 first 为刻子（三张相同）。
        if counts[first] >= 3 {
            counts[first] -= 3
            if canFormMelds(&counts) {
                counts[first] += 3
                return true
            }
            counts[first] += 3
        }

        // 尝试 2：以 first 为顺子起点（first, first+1, first+2）。
        // 仅数牌可组成顺子，且不能跨花色（同花色内点数 1..7 才能起头）。
        if canStartRun(first) {
            if counts[first] >= 1 && counts[first + 1] >= 1 && counts[first + 2] >= 1 {
                counts[first] -= 1
                counts[first + 1] -= 1
                counts[first + 2] -= 1
                if canFormMelds(&counts) {
                    counts[first] += 1
                    counts[first + 1] += 1
                    counts[first + 2] += 1
                    return true
                }
                counts[first] += 1
                counts[first + 1] += 1
                counts[first + 2] += 1
            }
        }

        // 两种拆法都失败 → 此分支不可行。
        return false
    }

    /// 判断某编码能否作为顺子的起点。
    /// 字牌不行；数牌需保证 first, first+1, first+2 在同一花色内。
    private static func canStartRun(_ value: Int) -> Bool {
        if value >= Tile.honorStart {
            return false   // 字牌没有顺子
        }
        // 每个花色占 9 个连续编码，组内偏移 0..6 才能起一个顺子。
        let offsetInSuit = value % 9
        return offsetInSuit <= 6
    }
}
