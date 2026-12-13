import Darwin
import Foundation

/// CPU / 内存 / 磁盘的采样器。
///
/// 刻意**不做定时器**：只有面板打开时才由 `PanelController` 每 2 秒调一次 `refresh()`，
/// 面板关闭后一次都不采样。这样菜单栏常驻期间这块代码完全不消耗 CPU。
public final class SystemMetricsMonitor {

    public private(set) var state = MetricsState()
    public var onChange: ((MetricsState) -> Void)?

    private var previousCPU: (user: UInt64, system: UInt64, idle: UInt64, nice: UInt64)?

    public init() {}

    public func refresh() {
        var next = state
        next.cpuLoad = sampleCPU()
        let memory = sampleMemory()
        next.memoryUsed = memory.used
        next.memoryTotal = memory.total
        let disk = sampleDisk()
        next.diskUsed = disk.used
        next.diskTotal = disk.total

        guard next != state else { return }
        state = next
        onChange?(next)
    }

    // MARK: - CPU

    /// 用 `host_processor_info` 的累计 tick 做差分，得到「自上次采样以来」的占用率。
    /// 第一次调用没有基线，直接返回 0，避免把开机以来的平均值当成瞬时值。
    private func sampleCPU() -> Double {
        var cpuCount: natural_t = 0
        var info: processor_info_array_t?
        var infoCount: mach_msg_type_number_t = 0

        let result = host_processor_info(
            mach_host_self(),
            PROCESSOR_CPU_LOAD_INFO,
            &cpuCount,
            &info,
            &infoCount
        )
        guard result == KERN_SUCCESS, let info else { return state.cpuLoad }
        defer {
            vm_deallocate(
                mach_task_self_,
                vm_address_t(UInt(bitPattern: info)),
                vm_size_t(Int(infoCount) * MemoryLayout<integer_t>.stride)
            )
        }

        var user: UInt64 = 0
        var system: UInt64 = 0
        var idle: UInt64 = 0
        var nice: UInt64 = 0
        for index in 0..<Int(cpuCount) {
            let base = Int(CPU_STATE_MAX) * index
            user += UInt64(info[base + Int(CPU_STATE_USER)])
            system += UInt64(info[base + Int(CPU_STATE_SYSTEM)])
            idle += UInt64(info[base + Int(CPU_STATE_IDLE)])
            nice += UInt64(info[base + Int(CPU_STATE_NICE)])
        }

        defer { previousCPU = (user, system, idle, nice) }
        guard let previous = previousCPU else { return 0 }

        let deltaUser = user &- previous.user
        let deltaSystem = system &- previous.system
        let deltaIdle = idle &- previous.idle
        let deltaNice = nice &- previous.nice
        let deltaTotal = deltaUser + deltaSystem + deltaIdle + deltaNice
        guard deltaTotal > 0 else { return state.cpuLoad }

        let busy = deltaUser + deltaSystem + deltaNice
        return min(1, Double(busy) / Double(deltaTotal))
    }

    // MARK: - 内存

    /// 与「活动监视器」的「已使用内存」口径一致：App 内存 + 联动内存 + 压缩内存。
    private func sampleMemory() -> (used: UInt64, total: UInt64) {
        let total = ProcessInfo.processInfo.physicalMemory

        var stats = vm_statistics64_data_t()
        var count = mach_msg_type_number_t(
            MemoryLayout<vm_statistics64_data_t>.stride / MemoryLayout<integer_t>.stride)
        let result = withUnsafeMutablePointer(to: &stats) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { rebound in
                host_statistics64(mach_host_self(), HOST_VM_INFO64, rebound, &count)
            }
        }
        guard result == KERN_SUCCESS else { return (state.memoryUsed, total) }

        let pageSize = UInt64(vm_kernel_page_size)
        let usedPages =
            UInt64(stats.active_count)
            + UInt64(stats.wire_count)
            + UInt64(stats.compressor_page_count)
        return (min(usedPages * pageSize, total), total)
    }

    // MARK: - 磁盘

    private func sampleDisk() -> (used: Int64, total: Int64) {
        guard
            let attributes = try? FileManager.default.attributesOfFileSystem(forPath: "/"),
            let total = (attributes[.systemSize] as? NSNumber)?.int64Value,
            let free = (attributes[.systemFreeSize] as? NSNumber)?.int64Value,
            total > 0
        else { return (state.diskUsed, state.diskTotal) }
        return (max(0, total - free), total)
    }
}
