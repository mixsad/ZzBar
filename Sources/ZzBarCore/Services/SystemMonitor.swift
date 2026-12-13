import Foundation

/// 三个子监控器的聚合层。
///
/// 职责：
/// - 合并多源事件，输出"整份快照"给 UI；
/// - 用 `EventCoalescer` 限制刷新频率（默认 350ms），避免信号抖动引发的重绘风暴；
/// - 在系统睡眠 / 锁屏时暂停，醒来时全量重读一次。
public final class SystemMonitor {

    public private(set) var snapshot = BarSnapshot.empty
    public var onSnapshot: ((BarSnapshot) -> Void)?
    /// 默认输出切到耳机时转发一次，供菜单栏播放 2.5 s 动画。
    public var onHeadphonesConnected: (() -> Void)?

    public private(set) var isPaused = false

    private let wifiMonitor = WiFiMonitor()
    private let volumeMonitor = VolumeMonitor()
    private let batteryMonitor = BatteryMonitor()
    private let metricsMonitor = SystemMetricsMonitor()
    private let coalescer = EventCoalescer(interval: 0.35)

    public init() {}

    public func start() {
        wifiMonitor.onChange = { [weak self] _ in self?.rebuild() }
        volumeMonitor.onChange = { [weak self] _ in self?.rebuild() }
        volumeMonitor.onHeadphonesConnected = { [weak self] in self?.onHeadphonesConnected?() }
        batteryMonitor.onChange = { [weak self] _ in self?.rebuild() }
        metricsMonitor.onChange = { [weak self] _ in self?.rebuild() }

        wifiMonitor.start()
        volumeMonitor.start()
        batteryMonitor.start()
        rebuild(force: true)
    }

    public func stop() {
        wifiMonitor.stop()
        volumeMonitor.stop()
        batteryMonitor.stop()
        coalescer.cancel()
    }

    /// 面板打开、系统唤醒、用户点刷新时调用。
    /// `includeMetrics` 只在面板打开时打开——菜单栏图标不需要 CPU/内存，就别采样。
    public func refreshAll(includeMetrics: Bool = false) {
        guard !isPaused else { return }
        wifiMonitor.refresh()
        volumeMonitor.refresh()
        batteryMonitor.refresh()
        if includeMetrics { metricsMonitor.refresh() }
        rebuild(force: true)
    }

    /// 面板打开期间每 2 秒调用一次，让面板里的 CPU / 内存是「活的」。
    public func refreshMetrics() {
        guard !isPaused else { return }
        metricsMonitor.refresh()
        rebuild(force: true)
    }

    public func setPaused(_ paused: Bool) {
        guard paused != isPaused else { return }
        isPaused = paused
        coalescer.setPaused(paused)
        if !paused {
            refreshAll()
        }
    }

    // MARK: - 用户操作

    @discardableResult
    public func setWiFiPower(_ on: Bool) -> Bool {
        wifiMonitor.setPower(on)
    }

    public func setVolume(_ level: Double) {
        volumeMonitor.setLevel(level)
    }

    public func setMuted(_ muted: Bool) {
        volumeMonitor.setMuted(muted)
    }

    public func toggleMute() {
        volumeMonitor.toggleMute()
    }

    // MARK: - 合并

    private func rebuild(force: Bool = false) {
        guard !isPaused else { return }
        let next = BarSnapshot(
            wifi: wifiMonitor.state,
            volume: volumeMonitor.state,
            battery: batteryMonitor.state,
            metrics: metricsMonitor.state,
            updatedAt: Date()
        )
        guard
            force || next.wifi != snapshot.wifi
                || next.volume != snapshot.volume
                || next.battery != snapshot.battery
                || next.metrics != snapshot.metrics
        else { return }

        snapshot = next
        let callback = onSnapshot
        coalescer.schedule { [weak self] in
            guard let self else { return }
            callback?(self.snapshot)
        }
    }
}
