import CoreWLAN
import Foundation

/// Wi-Fi 状态监听。
///
/// 只依赖 `CWWiFiClient` 的系统事件（电源、SSID、链路、链路质量），
/// 不调用 `scanForNetworks`（那是主动扫描，会点亮射频并显著耗电）。
/// 事件稀疏时也仅做一次轻量的属性读取。
public final class WiFiMonitor: NSObject, CWEventDelegate {

    public private(set) var state = WiFiState()
    public var onChange: ((WiFiState) -> Void)?

    private let client = CWWiFiClient.shared()
    private var isMonitoring = false
    private let emitQueue = DispatchQueue.main

    /// 链路质量事件在信号抖动时会一秒来好几次，每次都是跨进程读属性。
    /// 这里做 2 s 合并：先到的立刻读，之后的事件最多补一次。
    private let coalesceInterval: TimeInterval = 2
    /// 信号强度抖动不值得跨进程读一遍：图标够用就行，10 s 一次。
    private let linkQualityInterval: TimeInterval = 10
    private var lastRefreshAt: Date = .distantPast
    private var pendingRefresh: DispatchWorkItem?

    public override init() {
        super.init()
    }

    public func start() {
        guard !isMonitoring else { return }
        client.delegate = self
        let events: [CWEventType] = [.powerDidChange, .ssidDidChange, .linkDidChange, .linkQualityDidChange]
        for event in events {
            do {
                try client.startMonitoringEvent(with: event)
            } catch {
                ZzLog.wifi.debug(
                    "注册 Wi-Fi 事件失败 \(String(describing: event)): \(error.localizedDescription, privacy: .public)"
                )
            }
        }
        isMonitoring = true
        refresh()
    }

    public func stop() {
        pendingRefresh?.cancel()
        pendingRefresh = nil
        guard isMonitoring else { return }
        try? client.stopMonitoringAllEvents()
        client.delegate = nil
        isMonitoring = false
    }

    /// 主动重读一次。仅在面板打开、系统唤醒、用户手动刷新时调用。
    public func refresh() {
        lastRefreshAt = Date()
        pendingRefresh?.cancel()
        pendingRefresh = nil
        guard let interface = client.interface() else {
            var offline = WiFiState()
            offline.isAvailable = false
            publish(offline)
            return
        }

        let powerOn = interface.powerOn()
        guard powerOn else {
            publish(WiFiState(powerOn: false, connected: false, isAvailable: true))
            return
        }

        let rssiValue = interface.rssiValue()
        let channel = interface.wlanChannel()
        let rate = interface.transmitRate()
        let connected = interface.serviceActive() && rssiValue < 0
        let band: String?
        switch channel?.channelBand {
        case .band5GHz: band = "5 GHz"
        case .band6GHz: band = "6 GHz"
        case .band2GHz: band = "2.4 GHz"
        default: band = nil
        }
        let next = WiFiState(
            powerOn: true,
            connected: connected,
            ssid: interface.ssid(),
            rssi: connected ? rssiValue : nil,
            channelNumber: channel?.channelNumber,
            bandLabel: band,
            transmitRateMbps: connected ? rate : nil,
            isAvailable: true
        )
        publish(next)
    }

    /// 开关 Wi-Fi。需要用户态权限即可，无需 root。
    @discardableResult
    public func setPower(_ on: Bool) -> Bool {
        guard let interface = client.interface() else { return false }
        do {
            try interface.setPower(on)
            // 系统事件会异步到达，这里先乐观更新一次，避免开关看起来"卡住"。
            var optimistic = state
            optimistic.powerOn = on
            if !on {
                optimistic.connected = false
                optimistic.ssid = nil
                optimistic.rssi = nil
                optimistic.transmitRateMbps = nil
            }
            publish(optimistic)
            return true
        } catch {
            ZzLog.wifi.error("切换 Wi-Fi 失败: \(error.localizedDescription, privacy: .public)")
            return false
        }
    }

    private func publish(_ next: WiFiState) {
        guard next != state else { return }
        state = next
        let callback = onChange
        emitQueue.async {
            callback?(next)
        }
    }

    /// 事件驱动的刷新入口：合并密集的链路质量回调，避免每秒数次 XPC 读。
    private func requestRefresh(after minimum: TimeInterval = 0) {
        let interval = max(coalesceInterval, minimum)
        let elapsed = Date().timeIntervalSince(lastRefreshAt)
        if elapsed >= interval {
            refresh()
            return
        }
        guard pendingRefresh == nil else { return }
        let delay = interval - elapsed
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.pendingRefresh = nil
            self.refresh()
        }
        pendingRefresh = work
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }

    // MARK: - CWEventDelegate

    public func powerStateDidChangeForWiFiInterface(withName interfaceName: String) {
        requestRefresh()
    }

    public func ssidDidChangeForWiFiInterface(withName interfaceName: String) {
        requestRefresh()
    }

    public func linkDidChangeForWiFiInterface(withName interfaceName: String) {
        requestRefresh()
    }

    public func linkQualityDidChangeForWiFiInterface(
        withName interfaceName: String, rssi: Int, transmitRate: Double
    ) {
        requestRefresh(after: linkQualityInterval)
    }

    public func clientConnectionInterrupted() {
        ZzLog.wifi.notice("CoreWLAN 连接中断，稍后重读状态")
        refresh()
    }
}
