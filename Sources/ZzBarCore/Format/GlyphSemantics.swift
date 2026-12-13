import Foundation

/// 纯展示逻辑：把原始数值翻译成单位符号、阈值档位与文案。
/// 这里不 import AppKit，便于在 Linux/CI 上跑单测。
public enum GlyphSemantics {

    // MARK: - Wi-Fi

    /// RSSI(dBm) → 0...3 格信号。未连接一律为 0。
    public static func wifiBars(rssi: Int?, connected: Bool) -> Int {
        guard connected, let rssi, rssi < 0 else { return 0 }
        switch rssi {
        case (-60)...: return 3
        case (-72)...: return 2
        case (-85)...: return 1
        default: return 1
        }
    }

    /// 图标透明度分档，用来在只有一枚 Wi-Fi 图标时表达强弱。
    public static func wifiAlpha(bars: Int) -> Double {
        switch bars {
        case 3: return 1.0
        case 2: return 0.78
        case 1: return 0.55
        default: return 0.4
        }
    }

    public static func wifiSymbol(powerOn: Bool, connected: Bool) -> String {
        if !powerOn { return "wifi.slash" }
        return connected ? "wifi" : "wifi.exclamationmark"
    }

    public static func wifiSummary(_ state: WiFiState) -> String {
        if !state.isAvailable { return "未检测到无线网卡" }
        if !state.powerOn { return "已关闭" }
        guard state.connected else { return "未连接" }
        var parts: [String] = []
        if let channel = state.channelNumber {
            let band = state.bandLabel ?? "无线局域网"
            parts.append("\(band) · 信道 \(channel)")
        }
        if let rssi = state.rssi {
            parts.append("\(rssi) dBm")
        }
        return parts.isEmpty ? "已连接" : parts.joined(separator: " · ")
    }

    // MARK: - 音量

    /// 0 = 静音，1...3 = 弱/中/强。
    public static func volumeLevel(level: Double, muted: Bool) -> Int {
        if muted || level <= 0.001 { return 0 }
        switch level {
        case ..<0.34: return 1
        case ..<0.67: return 2
        default: return 3
        }
    }

    public static func volumeSymbol(level: Double, muted: Bool) -> String {
        switch volumeLevel(level: level, muted: muted) {
        case 0: return "speaker.slash.fill"
        case 1: return "speaker.wave.1.fill"
        case 2: return "speaker.wave.2.fill"
        default: return "speaker.wave.3.fill"
        }
    }

    // MARK: - 电池

    public static func batteryFraction(percent: Int?) -> Double {
        guard let percent else { return 0 }
        return max(0, min(1, Double(percent) / 100))
    }

    /// 面板里用的 SF Symbol；菜单栏图标是手绘的，不依赖这里。
    public static func batterySymbol(percent: Int?, charging: Bool) -> String {
        if charging { return "battery.100.bolt" }
        guard let percent else { return "battery.0" }
        switch percent {
        case ..<13: return "battery.0"
        case ..<38: return "battery.25"
        case ..<63: return "battery.50"
        case ..<88: return "battery.75"
        default: return "battery.100"
        }
    }

    /// 低电量阈值与系统一致（20%）。
    public static func isLowBattery(_ state: BatteryState) -> Bool {
        guard let percent = state.percent else { return false }
        return percent <= 20 && !state.isCharging
    }
}

extension GlyphSemantics {
    /// 状态栏最多展示的摘要文本，避免在菜单栏里堆字。
    public static func menuBarText(_ snapshot: BarSnapshot, showPercent: Bool) -> String? {
        guard showPercent else { return nil }
        if let percent = snapshot.battery.percent {
            return "\(percent)%"
        }
        return nil
    }
}
