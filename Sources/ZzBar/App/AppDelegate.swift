import AppKit
import ZzBarCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {

    private let monitor = SystemMonitor()
    private let preferences = Preferences()
    private var statusController: StatusItemController?
    private var panelController: PanelController?
    private let hotKeys = HotKeyCenter()

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        terminateOtherCopies()

        let model = PanelModel(snapshot: monitor.snapshot)
        let actions = PanelActions(
            setWiFiPower: { [weak self] enabled in
                guard let self else { return }
                if !self.monitor.setWiFiPower(enabled) {
                    ZzLog.app.error("Wi-Fi 开关未生效")
                }
            },
            setVolume: { [weak self] level in
                self?.monitor.setVolume(level)
            },
            toggleMute: { [weak self] in
                self?.monitor.toggleMute()
            },
            refresh: { [weak self] in
                self?.monitor.refreshAll()
            },
            showWiFiMenu: { [weak self] in
                self?.panelController?.showWiFiMenu()
            },
            openWiFiSettings: {
                Self.openSettings("x-apple.systempreferences:com.apple.wifi-settings-extension")
            },
            openLocationSettings: {
                Self.openSettings(
                    "x-apple.systempreferences:com.apple.preference.security?Privacy_LocationServices")
            },
            openSoundSettings: {
                Self.openSettings("x-apple.systempreferences:com.apple.Sound-Settings.extension")
            },
            openBatterySettings: {
                Self.openSettings("x-apple.systempreferences:com.apple.Battery-Settings.extension")
            },
            openSystemSettings: {
                Self.openSettings("x-apple.systempreferences:")
            },
            quit: {
                NSApp.terminate(nil)
            }
        )

        panelController = PanelController(
            model: model,
            preferences: preferences,
            actions: actions,
            onRefresh: { [weak self] in self?.monitor.refreshMetrics() }
        )

        statusController = StatusItemController(preferences: preferences)
        statusController?.onPrimaryClick = { [weak self] button in
            self?.panelController?.toggle(relativeTo: button)
        }

        monitor.onSnapshot = { [weak self] snapshot in
            guard let self else { return }
            self.statusController?.update(snapshot: snapshot)
            self.panelController?.update(snapshot: snapshot)
        }

        monitor.onHeadphonesConnected = { [weak self] in
            self?.statusController?.playHeadphoneCue()
        }

        monitor.start()
        statusController?.update(snapshot: monitor.snapshot)
        observeSystemPowerEvents()

        // 菜单栏空间被占满时（系统会把新条目折叠进溢出区），热键仍然能呼出面板。
        hotKeys.register { [weak self] in
            self?.panelController?.showAttachedToMenuBar()
        }

        // 开发用：`ZZBAR_DEBUG_WIFI=1` 启动即拉起 Wi-Fi 弹窗，方便出文档截图。
        if ProcessInfo.processInfo.environment["ZZBAR_DEBUG_WIFI"] == "1" {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in
                self?.panelController?.showWiFiMenu()
            }
        }

        // 开发用：`ZZBAR_DEBUG_CUE=1` 启动即播放一次耳机动画，方便出文档截图。
        if ProcessInfo.processInfo.environment["ZZBAR_DEBUG_CUE"] == "1" {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in
                self?.statusController?.playHeadphoneCue()
            }
        }

        ZzLog.app.notice("ZzBar 已启动")
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    /// 菜单栏程序最容易出的问题：开了两份，抢同一个 NSStatusItem。这里只留一个。
    private func terminateOtherCopies() {
        guard let bundleID = Bundle.main.bundleIdentifier else { return }
        let current = ProcessInfo.processInfo.processIdentifier
        for app in NSRunningApplication.runningApplications(withBundleIdentifier: bundleID) {
            guard app.processIdentifier != current else { continue }
            ZzLog.app.notice("发现重复实例 pid=\(app.processIdentifier, privacy: .public)，让它退出")
            app.forceTerminate()
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        hotKeys.unregister()
        monitor.stop()
    }

    // MARK: - 休眠 / 锁屏

    /// 睡眠与锁屏期间暂停刷新：菜单栏不可见，没必要为它读传感器。
    private func observeSystemPowerEvents() {
        let workspace = NSWorkspace.shared.notificationCenter
        workspace.addObserver(forName: NSWorkspace.willSleepNotification, object: nil, queue: .main) {
            [weak self] _ in
            Task { @MainActor in
                self?.monitor.setPaused(true)
            }
        }
        workspace.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) {
            [weak self] _ in
            Task { @MainActor in
                self?.monitor.setPaused(false)
            }
        }

        let distributed = DistributedNotificationCenter.default()
        distributed.addObserver(
            forName: Notification.Name("com.apple.screenIsLocked"), object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.monitor.setPaused(true)
            }
        }
        distributed.addObserver(
            forName: Notification.Name("com.apple.screenIsUnlocked"), object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.monitor.setPaused(false)
            }
        }
    }

    private static func openSettings(_ urlString: String) {
        guard let url = URL(string: urlString) else { return }
        NSWorkspace.shared.open(url)
    }
}
