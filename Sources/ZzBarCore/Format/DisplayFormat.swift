import Foundation

/// 面向中文界面的展示格式化。所有字符串集中在这里，便于后续接 Localizable。
public enum DisplayFormat {

    public static func percent(_ value: Double) -> String {
        "\(Int((value * 100).rounded()))%"
    }

    public static func batteryPercent(_ percent: Int?) -> String {
        guard let percent else { return "—" }
        return "\(max(0, min(100, percent)))%"
    }

    /// 分钟 → "4 小时 12 分" / "48 分" / "1 小时"。
    public static func duration(minutes: Int?) -> String {
        guard let minutes, minutes > 0 else { return "—" }
        let hours = minutes / 60
        let mins = minutes % 60
        if hours == 0 { return "\(mins) 分" }
        if mins == 0 { return "\(hours) 小时" }
        return "\(hours) 小时 \(mins) 分"
    }

    /// 充电剩余时间更常说"充满还需"。
    public static func chargingDuration(minutes: Int?) -> String {
        guard let minutes, minutes > 0 else { return "正在计算…" }
        return "充满还需 " + duration(minutes: minutes)
    }

    public static func rssi(_ value: Int?) -> String {
        guard let value, value < 0 else { return "—" }
        return "\(value) dBm"
    }

    /// 速率：433 Mbps / 1.2 Gbps。
    public static func rate(_ mbps: Double?) -> String {
        guard let mbps, mbps > 0 else { return "—" }
        if mbps >= 1000 {
            let gbps = mbps / 1000
            return String(format: "%.1f Gbps", gbps)
        }
        return "\(Int(mbps.rounded())) Mbps"
    }

    public static func batteryCondition(_ raw: String?) -> String {
        guard let raw, !raw.isEmpty else { return "—" }
        switch raw.lowercased() {
        case "good": return "状况正常"
        case "fair": return "状况一般"
        case "poor": return "建议维修"
        case "service battery": return "建议维修"
        default: return raw
        }
    }

    public static func cycleCount(_ count: Int?) -> String {
        guard let count else { return "—" }
        return "\(count) 次循环"
    }

    /// "刚刚" / "12 秒前"，用于面板底部的刷新提示，不触发计时器。
    public static func relativeTime(since date: Date, now: Date = Date()) -> String {
        let seconds = Int(now.timeIntervalSince(date))
        if seconds < 2 { return "刚刚" }
        if seconds < 60 { return "\(seconds) 秒前" }
        let minutes = seconds / 60
        if minutes < 60 { return "\(minutes) 分钟前" }
        return "\(minutes / 60) 小时前"
    }

    // MARK: - 面板（中文）

    /// 字节 → "4.8 GB" / "116.56 GB" / "16 GB"：两位小数，去掉多余的 0。
    public static func bytes(_ value: Double) -> String {
        let units = ["B", "KB", "MB", "GB", "TB"]
        var amount = max(0, value)
        var unit = 0
        while amount >= 1024, unit < units.count - 1 {
            amount /= 1024
            unit += 1
        }
        if unit == 0 { return "\(Int(amount.rounded())) \(units[unit])" }
        var text = String(format: "%.2f", amount)
        while text.hasSuffix("0") { text.removeLast() }
        if text.hasSuffix(".") { text.removeLast() }
        return "\(text) \(units[unit])"
    }

    /// "4.8 GB of 16 GB used"
    public static func usageCaption(used: Double, total: Double) -> String {
        "已用 \(bytes(used)) / \(bytes(total))"
    }

    /// "On battery · 5 h 20 min left"
    public static func batteryCaption(_ state: BatteryState) -> String {
        func hoursMinutes(_ minutes: Int) -> String {
            let hours = minutes / 60
            let mins = minutes % 60
            if hours == 0 { return "\(mins) 分钟" }
            if mins == 0 { return "\(hours) 小时" }
            return "\(hours) 小时 \(mins) 分钟"
        }

        if state.isCharging {
            if let minutes = state.minutesToFull, minutes > 0 {
                return "充电中 · 还有 \(hoursMinutes(minutes))充满"
            }
            return "充电中"
        }
        if state.isPluggedIn {
            return "已接电源 · 未充电"
        }
        if let minutes = state.minutesToEmpty, minutes > 0 {
            return "电池供电 · 剩余 \(hoursMinutes(minutes))"
        }
        return "电池供电"
    }

    /// Wi-Fi 行右侧文案：SSID / Off / Not connected。
    public static func wifiTrailing(_ state: WiFiState) -> String {
        if !state.isAvailable { return "不可用" }
        if !state.powerOn { return "已关闭" }
        guard state.connected else { return "未连接" }
        return state.ssid ?? "已连接"
    }

    public static func percentValue(_ fraction: Double) -> String {
        "\(Int((max(0, min(1, fraction)) * 100).rounded()))%"
    }
}
