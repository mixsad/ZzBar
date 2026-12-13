import Combine
import Foundation
import ZzBarCore

/// 面板的可观察状态。所有变更都发生在主线程，SwiftUI 只按需重绘。
@MainActor
final class PanelModel: ObservableObject {
    @Published var snapshot: BarSnapshot
    @Published var isPresented = false
    @Published var showsSettings = false

    init(snapshot: BarSnapshot) {
        self.snapshot = snapshot
    }
}

/// 面板向外暴露的动作集合。用闭包注入，避免 UI 直接依赖监控实现。
struct PanelActions {
    var setWiFiPower: (Bool) -> Void
    var setVolume: (Double) -> Void
    var toggleMute: () -> Void
    var refresh: () -> Void
    /// 点 Wi-Fi 行：拉起复刻系统的那块 Wi-Fi 菜单。
    var showWiFiMenu: () -> Void
    var openWiFiSettings: () -> Void
    var openLocationSettings: () -> Void
    var openSoundSettings: () -> Void
    var openBatterySettings: () -> Void
    var openSystemSettings: () -> Void
    var quit: () -> Void
}
