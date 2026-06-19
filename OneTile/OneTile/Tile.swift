//
//  Tile.swift
//  OneTile
//
//  麻将牌的统一编码与元信息。
//
//  编码约定（0...33，共 34 种）：
//    0...8   = 一万...九万 (man / 萬子)
//    9...17  = 一筒...九筒 (pin / 筒子)
//    18...26 = 一索...九索 (sou / 索子)
//    27      = 东风  East
//    28      = 南风  South
//    29      = 西风  West
//    30      = 北风  North
//    31      = 白板  White Dragon
//    32      = 发财  Green Dragon
//    33      = 红中  Red Dragon
//

import CoreGraphics

/// 花色分类。
enum Suit {
    case man     // 万
    case pin     // 筒
    case sou     // 索
    case honor   // 字牌（风牌 + 三元牌）
}

/// 单张牌的值对象。仅承载“它是什么牌”，不含任何视图状态。
struct Tile {

    /// 牌的总种类数。
    static let count = 34
    /// 字牌起始下标。
    static let honorStart = 27

    /// 0...33 的编码。
    let value: Int

    init(_ value: Int) {
        self.value = value
    }

    /// 所属花色。
    var suit: Suit {
        if value < 9 {
            return .man
        } else if value < 18 {
            return .pin
        } else if value < 27 {
            return .sou
        } else {
            return .honor
        }
    }

    /// 数牌的点数 1...9；字牌返回 0。
    var number: Int {
        switch suit {
        case .man:
            return value + 1
        case .pin:
            return value - 9 + 1
        case .sou:
            return value - 18 + 1
        case .honor:
            return 0
        }
    }

    /// 是否字牌。
    var isHonor: Bool {
        return value >= Tile.honorStart
    }

    /// 是否为可显示的“鸟形”一索（视图里画成绿孔雀）。
    var isOneOfBamboo: Bool {
        return value == 18
    }

    /// 字牌的种类下标 0...6（东南西北白发中）。非字牌返回 -1。
    var honorIndex: Int {
        guard isHonor else { return -1 }
        return value - Tile.honorStart
    }

    /// 英文长名，用于听牌分析等文字场景。
    var longName: String {
        switch suit {
        case .man:
            return "\(number) Man"
        case .pin:
            return "\(number) Pin"
        case .sou:
            return "\(number) Sou"
        case .honor:
            let names = ["East", "South", "West", "North",
                         "White Dragon", "Green Dragon", "Red Dragon"]
            return names[honorIndex]
        }
    }

    /// 简短标签（用于河里/分析的小字）。
    var shortLabel: String {
        switch suit {
        case .man:
            return "\(number)m"
        case .pin:
            return "\(number)p"
        case .sou:
            return "\(number)s"
        case .honor:
            let labels = ["E", "S", "W", "N", "Wh", "Gr", "Rd"]
            return labels[honorIndex]
        }
    }
}

/// 把一组编码格式化成可读字符串，如 "1m 2m 3m E E"。
func formatTiles(_ values: [Int]) -> String {
    return values.map { Tile($0).shortLabel }.joined(separator: " ")
}
