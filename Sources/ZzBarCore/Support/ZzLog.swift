import Foundation
import os

/// 统一日志出口。用 os.Logger 而不是 print：
/// 可被 Console.app 过滤、无字符串拼接开销、Release 下也几乎零成本。
public enum ZzLog {
    private static let subsystem = "com.innerai.zzbar"

    public static let app = Logger(subsystem: subsystem, category: "app")
    public static let status = Logger(subsystem: subsystem, category: "status")
    public static let wifi = Logger(subsystem: subsystem, category: "wifi")
    public static let audio = Logger(subsystem: subsystem, category: "audio")
    public static let battery = Logger(subsystem: subsystem, category: "battery")
    public static let panel = Logger(subsystem: subsystem, category: "panel")
}
