import Foundation
import IOKit
import IOKit.ps

/// 电池 / 供电监听。
///
/// 数据源分两路：
/// - `IOPSNotificationCreateRunLoopSource`：电量、充放电、剩余时间的主来源，系统变更才回调；
/// - IORegistry 的 `AppleSmartBattery`：补充循环次数、健康状态这类低频静态信息，仅在回调时读一次。
public final class BatteryMonitor {

    public private(set) var state = BatteryState()
    public var onChange: ((BatteryState) -> Void)?

    private var runLoopSource: CFRunLoopSource?
    private let emitQueue = DispatchQueue.main

    public init() {}

    public func start() {
        guard runLoopSource == nil else { return }
        let created = IOPSNotificationCreateRunLoopSource(
            { context in
                guard let context else { return }
                let monitor = Unmanaged<BatteryMonitor>.fromOpaque(context).takeUnretainedValue()
                monitor.refresh()
            }, Unmanaged.passUnretained(self).toOpaque())

        if let source = created?.takeRetainedValue() {
            CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
            runLoopSource = source
        } else {
            ZzLog.battery.error("无法创建电源通知源")
        }
        refresh()
    }

    public func stop() {
        if let runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
            self.runLoopSource = nil
        }
    }

    public func refresh() {
        var next = readPowerSource() ?? BatteryState(isAvailable: false)
        let registry = readSmartBattery()
        next.cycleCount = registry.cycleCount
        next.healthPercent = registry.healthPercent
        next.condition = registry.condition
        next.isLowPowerMode = ProcessInfo.processInfo.isLowPowerModeEnabled
        publish(next)
    }

    // MARK: - IOPS

    private func readPowerSource() -> BatteryState? {
        guard let blob = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
            let list = IOPSCopyPowerSourcesList(blob)?.takeRetainedValue() as? [CFTypeRef]
        else { return nil }

        for item in list {
            guard
                let description = IOPSGetPowerSourceDescription(blob, item)?.takeUnretainedValue()
                    as? [String: Any]
            else { continue }
            guard (description["Is Present"] as? Bool) ?? true else { continue }

            let current = description["Current Capacity"] as? Int
            let maxCapacity = description["Max Capacity"] as? Int
            let charging = (description["Is Charging"] as? Bool) ?? false
            let sourceState = description["Power Source State"] as? String
            let pluggedIn = sourceState == "AC Power"
            let toEmpty = description["Time to Empty"] as? Int
            let toFull = description["Time to Full Charge"] as? Int
            let condition = description["BatteryHealthCondition"] as? String

            var percent: Int?
            if let current, let maxCapacity, maxCapacity > 0 {
                percent = Int((Double(current) / Double(maxCapacity) * 100).rounded())
            } else if let current {
                percent = current
            }

            return BatteryState(
                percent: percent.map { max(0, min(100, $0)) },
                isCharging: charging,
                isPluggedIn: pluggedIn,
                minutesToEmpty: (toEmpty ?? -1) > 0 ? toEmpty : nil,
                minutesToFull: (toFull ?? -1) > 0 ? toFull : nil,
                cycleCount: nil,
                condition: condition,
                isLowPowerMode: ProcessInfo.processInfo.isLowPowerModeEnabled,
                isAvailable: percent != nil
            )
        }
        return nil
    }

    // MARK: - IORegistry

    private struct SmartBatteryInfo {
        var cycleCount: Int?
        var healthPercent: Int?
        var condition: String?
    }

    private func readSmartBattery() -> SmartBatteryInfo {
        var info = SmartBatteryInfo()
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSmartBattery"))
        guard service != IO_OBJECT_NULL else { return info }
        defer { IOObjectRelease(service) }

        if let value = IORegistryEntryCreateCFProperty(
            service, "CycleCount" as CFString, kCFAllocatorDefault, 0)?
            .takeRetainedValue() as? Int
        {
            info.cycleCount = value
        }
        if let value = IORegistryEntryCreateCFProperty(
            service, "BatteryHealth" as CFString, kCFAllocatorDefault, 0)?
            .takeRetainedValue() as? String, !value.isEmpty
        {
            info.condition = value
        }
        // 健康度 = BatteryData.MaxCapacity（相对设计容量的百分比）
        if let data = IORegistryEntryCreateCFProperty(
            service, "BatteryData" as CFString, kCFAllocatorDefault, 0)?
            .takeRetainedValue() as? [String: Any],
            let health = data["MaxCapacity"] as? Int, (1...100).contains(health)
        {
            info.healthPercent = health
        }
        return info
    }

    private func publish(_ next: BatteryState) {
        guard next != state else { return }
        state = next
        let callback = onChange
        emitQueue.async {
            callback?(next)
        }
    }
}
