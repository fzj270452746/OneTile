//
//  Settings.swift
//  OneTile
//
//  用户偏好（震动反馈、是否看过玩法引导）。基于 UserDefaults 的轻量存储。
//

import Foundation

final class Settings {

    static let shared = Settings()

    private let defaults = UserDefaults.standard

    private enum Key {
        static let haptics = "ot.set.haptics"
        static let onboarded = "ot.set.onboarded"
    }

    private init() {
        // 首次安装默认开启震动。
        if defaults.object(forKey: Key.haptics) == nil {
            defaults.set(true, forKey: Key.haptics)
        }
    }

    /// 是否开启触感反馈。
    var hapticsEnabled: Bool {
        get { defaults.bool(forKey: Key.haptics) }
        set { defaults.set(newValue, forKey: Key.haptics) }
    }

    /// 是否看过玩法引导（用于首启自动弹出）。
    var hasOnboarded: Bool {
        get { defaults.bool(forKey: Key.onboarded) }
        set { defaults.set(newValue, forKey: Key.onboarded) }
    }
}
