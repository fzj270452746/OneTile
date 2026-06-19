//
//  Theme.swift
//  OneTile
//
//  全局视觉令牌（颜色 / 字体 / 间距）。所有 UIKit 界面统一从这里取值，
//  避免到处硬编码颜色，保证首页、选关、设置、对局风格一致。
//

import UIKit

enum Theme {

    // MARK: - 颜色

    /// 主背景（近黑深蓝）。
    static let bg = UIColor(red: 0.05, green: 0.06, blue: 0.09, alpha: 1.0)
    /// 抬升背景（卡片底）。
    static let card = UIColor(red: 0.12, green: 0.14, blue: 0.20, alpha: 1.0)
    /// 卡片描边。
    static let hairline = UIColor(white: 1.0, alpha: 0.10)
    /// 霓虹蓝（主行动色）。
    static let neon = UIColor(red: 0.12, green: 0.45, blue: 0.95, alpha: 1.0)
    /// 金色（连胜 / 高亮）。
    static let gold = UIColor(red: 1.0, green: 0.82, blue: 0.30, alpha: 1.0)
    /// 翠绿（成功 / 完成）。
    static let green = UIColor(red: 0.20, green: 0.80, blue: 0.55, alpha: 1.0)
    /// 警示橙红。
    static let danger = UIColor(red: 1.0, green: 0.42, blue: 0.38, alpha: 1.0)

    static let textPrimary = UIColor(white: 0.95, alpha: 1.0)
    static let textSecondary = UIColor(white: 0.62, alpha: 1.0)
    static let textFaint = UIColor(white: 0.42, alpha: 1.0)

    /// 难度对应色（1/2/3 星）。
    static func difficultyColor(_ d: Int) -> UIColor {
        switch d {
        case 1: return green
        case 2: return neon
        default: return UIColor(red: 0.85, green: 0.35, blue: 0.85, alpha: 1.0)
        }
    }

    // MARK: - 字体

    private static let monoName = "Menlo-Bold"
    private static let displayName = "AvenirNext-Bold"
    private static let displayHeavyName = "AvenirNext-Heavy"

    static func mono(_ size: CGFloat, weight: UIFont.Weight = .bold) -> UIFont {
        UIFont(name: monoName, size: size) ?? .monospacedSystemFont(ofSize: size, weight: weight)
    }

    static func display(_ size: CGFloat) -> UIFont {
        UIFont(name: displayName, size: size) ?? .systemFont(ofSize: size, weight: .bold)
    }

    static func displayHeavy(_ size: CGFloat) -> UIFont {
        UIFont(name: displayHeavyName, size: size) ?? .systemFont(ofSize: size, weight: .heavy)
    }
}
