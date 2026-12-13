import Foundation

/// Wi-Fi 的瞬时状态。所有字段来自 CoreWLAN 的系统通知，不做主动扫描。
public struct WiFiState: Equatable, Sendable {
    public var powerOn: Bool
    public var connected: Bool
    public var ssid: String?
    public var rssi: Int?
    public var channelNumber: Int?
    public var bandLabel: String?
    public var transmitRateMbps: Double?
    public var isAvailable: Bool

    public init(
        powerOn: Bool = false,
        connected: Bool = false,
        ssid: String? = nil,
        rssi: Int? = nil,
        channelNumber: Int? = nil,
        bandLabel: String? = nil,
        transmitRateMbps: Double? = nil,
        isAvailable: Bool = true
    ) {
        self.powerOn = powerOn
        self.connected = connected
        self.ssid = ssid
        self.rssi = rssi
        self.channelNumber = channelNumber
        self.bandLabel = bandLabel
        self.transmitRateMbps = transmitRateMbps
        self.isAvailable = isAvailable
    }
}

/// 默认输出设备的音量状态。
public struct VolumeState: Equatable, Sendable {
    public var level: Double
    public var isMuted: Bool
    public var deviceName: String
    public var isAvailable: Bool
    /// 当前默认输出是不是耳机类设备（蓝牙 / 有线耳机），用来触发菜单栏的耳机动画。
    public var isHeadphones: Bool

    public init(
        level: Double = 0,
        isMuted: Bool = false,
        deviceName: String = "",
        isAvailable: Bool = false,
        isHeadphones: Bool = false
    ) {
        self.level = level
        self.isMuted = isMuted
        self.deviceName = deviceName
        self.isAvailable = isAvailable
        self.isHeadphones = isHeadphones
    }

    /// 用于展示的百分比，静音时仍保留真实音量值，避免拖动时数值跳变。
    public var percent: Int { Int((max(0, min(1, level)) * 100).rounded()) }
    public var effectiveLevel: Double { isMuted ? 0 : level }
}

/// 电池 / 供电状态。
public struct BatteryState: Equatable, Sendable {
    public var percent: Int?
    public var isCharging: Bool
    public var isPluggedIn: Bool
    public var minutesToEmpty: Int?
    public var minutesToFull: Int?
    public var cycleCount: Int?
    public var healthPercent: Int?
    public var condition: String?
    public var isLowPowerMode: Bool
    public var isAvailable: Bool

    public init(
        percent: Int? = nil,
        isCharging: Bool = false,
        isPluggedIn: Bool = false,
        minutesToEmpty: Int? = nil,
        minutesToFull: Int? = nil,
        cycleCount: Int? = nil,
        healthPercent: Int? = nil,
        condition: String? = nil,
        isLowPowerMode: Bool = false,
        isAvailable: Bool = true
    ) {
        self.percent = percent
        self.isCharging = isCharging
        self.isPluggedIn = isPluggedIn
        self.minutesToEmpty = minutesToEmpty
        self.minutesToFull = minutesToFull
        self.cycleCount = cycleCount
        self.healthPercent = healthPercent
        self.condition = condition
        self.isLowPowerMode = isLowPowerMode
        self.isAvailable = isAvailable
    }
}

/// 系统负载（CPU / 内存 / 磁盘）。面板打开时低频采样，关闭后不采样。
public struct MetricsState: Equatable, Sendable {
    public var cpuLoad: Double
    public var memoryUsed: UInt64
    public var memoryTotal: UInt64
    public var diskUsed: Int64
    public var diskTotal: Int64

    public init(
        cpuLoad: Double = 0,
        memoryUsed: UInt64 = 0,
        memoryTotal: UInt64 = 0,
        diskUsed: Int64 = 0,
        diskTotal: Int64 = 0
    ) {
        self.cpuLoad = cpuLoad
        self.memoryUsed = memoryUsed
        self.memoryTotal = memoryTotal
        self.diskUsed = diskUsed
        self.diskTotal = diskTotal
    }

    public var cpuPercent: Int { Int((max(0, min(1, cpuLoad)) * 100).rounded()) }

    public var memoryFraction: Double {
        guard memoryTotal > 0 else { return 0 }
        return min(1, Double(memoryUsed) / Double(memoryTotal))
    }

    public var diskFraction: Double {
        guard diskTotal > 0 else { return 0 }
        return min(1, Double(diskUsed) / Double(diskTotal))
    }

    public var hasDisk: Bool { diskTotal > 0 }
}

/// 一次完整的状态快照。UI 只在快照变化时重绘，天然避免了无意义刷新。
public struct BarSnapshot: Equatable, Sendable {
    public var wifi: WiFiState
    public var volume: VolumeState
    public var battery: BatteryState
    public var metrics: MetricsState
    public var updatedAt: Date

    public init(
        wifi: WiFiState = WiFiState(),
        volume: VolumeState = VolumeState(),
        battery: BatteryState = BatteryState(),
        metrics: MetricsState = MetricsState(),
        updatedAt: Date = Date()
    ) {
        self.wifi = wifi
        self.volume = volume
        self.battery = battery
        self.metrics = metrics
        self.updatedAt = updatedAt
    }

    public static let empty = BarSnapshot()
}
