import AppKit
import Combine

/// 用户偏好。全部落在 UserDefaults，键名集中管理。
@MainActor
final class Preferences: ObservableObject {

    private enum Key {
        static let showBatteryNumber = "zzbar.showBatteryNumber"
        static let showLoadBars = "zzbar.showLoadBars"
        static let largerIcon = "zzbar.largerIcon"
        static let animations = "zzbar.animationsEnabled"
        static let headphoneCue = "zzbar.headphoneCue"
    }

    private let defaults: UserDefaults

    /// 环上方的电量数字。
    @Published var showBatteryNumber: Bool {
        didSet { defaults.set(showBatteryNumber, forKey: Key.showBatteryNumber) }
    }

    /// 图标右侧的 CPU / 内存两根竖条。
    @Published var showLoadBars: Bool {
        didSet { defaults.set(showLoadBars, forKey: Key.showLoadBars) }
    }

    /// 菜单栏图标放大一号（随菜单栏高度，最高 22 → 30.8 pt）。
    @Published var largerIcon: Bool {
        didSet { defaults.set(largerIcon, forKey: Key.largerIcon) }
    }

    /// 连接耳机时的 2.5 s 蓝色动画。
    @Published var headphoneCue: Bool {
        didSet { defaults.set(headphoneCue, forKey: Key.headphoneCue) }
    }

    @Published var animationsEnabled: Bool {
        didSet { defaults.set(animationsEnabled, forKey: Key.animations) }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        showBatteryNumber = defaults.object(forKey: Key.showBatteryNumber) as? Bool ?? true
        showLoadBars = defaults.object(forKey: Key.showLoadBars) as? Bool ?? false
        largerIcon = defaults.object(forKey: Key.largerIcon) as? Bool ?? true
        animationsEnabled = defaults.object(forKey: Key.animations) as? Bool ?? true
        headphoneCue = defaults.object(forKey: Key.headphoneCue) as? Bool ?? true
    }

    /// 系统「减弱动态效果」优先于应用内开关。
    var shouldAnimate: Bool {
        animationsEnabled && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    }
}
