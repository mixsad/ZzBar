import AppKit
import Combine
import ZzBarCore

/// 单个 NSStatusItem 的拥有者：合成环形图标、左键展开面板、右键菜单。
@MainActor
final class StatusItemController: NSObject {

    private let statusItem: NSStatusItem
    private let preferences: Preferences
    private var snapshot: BarSnapshot = .empty
    private var lastRenderKey = ""
    private var lastRenderedAppearanceName = ""
    private var cancellables: Set<AnyCancellable> = []
    private var cueTimer: Timer?
    private var cueStartedAt: CFTimeInterval = 0
    private var cueScale: Double = 0
    private var appearanceObservation: NSKeyValueObservation?

    var onPrimaryClick: ((NSStatusBarButton) -> Void)?

    init(preferences: Preferences) {
        self.preferences = preferences
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        super.init()

        guard let button = statusItem.button else { return }
        button.target = self
        button.action = #selector(handleClick)
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        button.imagePosition = .imageOnly
        button.toolTip = "ZzBar · 无线局域网 / 音量 / 电池"
        button.setAccessibilityLabel("System status")

        preferences.objectWillChange
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                DispatchQueue.main.async { self?.applyPreferences() }
            }
            .store(in: &cancellables)

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(appearanceChanged),
            name: NSApplication.didChangeScreenParametersNotification,
            object: nil
        )

        // 菜单栏自身的明暗会随壁纸/主题变化（Liquid Glass 下浅色系统也可能是深色菜单栏），
        // 按钮的 effectiveAppearance 一变就重画，否则旧配色的图标会"隐形"。
        //
        // 注意不能无条件 `force: true` 重画：给 button 赋 image 会让 AppKit 重新布局菜单栏，
        // 进而再次触发 effectiveAppearance 的 KVO，形成无限重绘循环把主线程打满。
        // 这里只比较解析后的 aqua / darkAqua 是否真的变了，没变就直接返回。
        appearanceObservation = button.observe(\.effectiveAppearance, options: [.new]) {
            [weak self] _, _ in
            DispatchQueue.main.async { self?.refreshAppearanceIfChanged() }
        }
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
        appearanceObservation?.invalidate()
    }

    // MARK: - 更新

    func update(snapshot: BarSnapshot) {
        self.snapshot = snapshot
        renderIfNeeded()
    }

    func applyPreferences() {
        renderIfNeeded(force: true)
    }

    /// 连接耳机：环内的 Wi-Fi 让位，蓝色耳机 0.24 s 升起、停 2.1 s、0.14 s 收回。
    func playHeadphoneCue() {
        guard preferences.headphoneCue, preferences.shouldAnimate else { return }
        cueTimer?.invalidate()
        cueStartedAt = CACurrentMediaTime()
        cueScale = 0
        renderIfNeeded(force: true)

        // 30 fps 足够顺，2.5 s 一共 75 帧，之后定时器立刻销毁。
        let timer = Timer(timeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
            // Timer 的回调在 main runloop 上跑，但闭包本身是 nonisolated 的。
            MainActor.assumeIsolated { self?.tickHeadphoneCue() }
        }
        timer.tolerance = 0.008
        RunLoop.main.add(timer, forMode: .common)
        cueTimer = timer
    }

    private func tickHeadphoneCue() {
        let elapsed = CACurrentMediaTime() - cueStartedAt
        if elapsed >= HeadphoneCue.duration {
            cueTimer?.invalidate()
            cueTimer = nil
            cueScale = 0
            renderIfNeeded(force: true)
            return
        }
        let next = HeadphoneCue.scale(at: elapsed)
        // 量化到 1/100，避免浮点抖动把缓存键冲掉。
        let quantized = (next * 100).rounded() / 100
        guard quantized != cueScale else { return }
        cueScale = quantized
        renderIfNeeded(force: true)
    }

    @objc private func appearanceChanged() {
        renderIfNeeded(force: true)
    }

    /// `effectiveAppearance` 的 KVO 在菜单栏重排时会反复触发（即使明暗没变）。
    /// 只有解析出的 aqua / darkAqua 真正翻转了才重画，避免自激循环。
    private func refreshAppearanceIfChanged() {
        let name = renderAppearance().name
        guard name.rawValue != lastRenderedAppearanceName else { return }
        renderIfNeeded()
    }

    private func renderIfNeeded(force: Bool = false) {
        guard let button = statusItem.button else { return }
        let appearance = renderAppearance()
        let key = [
            "\(snapshot.wifi.powerOn)", "\(snapshot.wifi.connected)",
            "\(snapshot.wifi.rssi ?? 0)",
            "\(snapshot.volume.isMuted)", "\(Int(snapshot.volume.level * 100))",
            "\(snapshot.battery.percent ?? -1)", "\(snapshot.battery.isCharging)",
            "\(snapshot.battery.isPluggedIn)", "\(snapshot.battery.isLowPowerMode)",
            "\(preferences.showBatteryNumber)", "\(preferences.showLoadBars)",
            "\(preferences.largerIcon)",
            "\(Int(snapshot.metrics.cpuLoad * 100))", "\(Int(snapshot.metrics.memoryFraction * 100))",
            "\(Int(cueScale * 100))",
            appearance.name.rawValue,
        ].joined(separator: "|")

        guard force || key != lastRenderKey else { return }
        lastRenderKey = key
        lastRenderedAppearanceName = appearance.name.rawValue

        let configuration = BarImageRenderer.Configuration(
            showBatteryNumber: preferences.showBatteryNumber,
            showLoadBars: preferences.showLoadBars,
            cpuLoad: snapshot.metrics.cpuLoad,
            memoryLoad: snapshot.metrics.memoryFraction,
            headphoneScale: cueScale,
            scale: preferences.largerIcon ? BarImageRenderer.largeScale : 1
        )
        button.image = BarImageRenderer.image(
            snapshot: snapshot,
            configuration: configuration,
            appearance: appearance
        )
        button.toolTip = toolTipText()
        button.setAccessibilityValue(toolTipText())
    }

    /// 菜单栏按钮的 `effectiveAppearance` 是 `vibrantLight/vibrantDark` 这种材质外观，
    /// 直接拿它画图会把 `labelColor` 解析成黑/白色，深色菜单栏上会出现"黑字黑底"。
    /// 但它决定了这一条菜单栏的真实明暗，因此以它为准，再映射回 `aqua / darkAqua`。
    ///
    /// 不能用 `NSApp.effectiveAppearance`：Liquid Glass 菜单栏会跟随壁纸变深，
    /// 系统还是浅色时 `NSApp` 依然返回 aqua，画出来就是黑图形配深色菜单栏。
    private func renderAppearance() -> NSAppearance {
        let source = statusItem.button?.effectiveAppearance ?? NSApp.effectiveAppearance
        let match = source.bestMatch(from: [.darkAqua, .aqua])
        return NSAppearance(named: match == .darkAqua ? .darkAqua : .aqua) ?? source
    }

    private func toolTipText() -> String {
        var lines: [String] = []
        lines.append("无线局域网 \(DisplayFormat.wifiTrailing(snapshot.wifi))")
        lines.append("音量 \(snapshot.volume.percent)%\(snapshot.volume.isMuted ? "（静音）" : "")")
        if let percent = snapshot.battery.percent {
            lines.append("电池 \(percent)% · \(DisplayFormat.batteryCaption(snapshot.battery))")
        }
        return lines.joined(separator: "\n")
    }

    // MARK: - 交互

    @objc private func handleClick() {
        let event = NSApp.currentEvent
        let isSecondary =
            event?.type == .rightMouseUp
            || event?.modifierFlags.contains(.control) == true
        if isSecondary {
            showContextMenu()
        } else if let button = statusItem.button {
            onPrimaryClick?(button)
        }
    }

    private func showContextMenu() {
        let menu = NSMenu()

        let open = NSMenuItem(title: "打开 ZzBar", action: #selector(openPanelFromMenu), keyEquivalent: "")
        open.target = self
        menu.addItem(open)
        menu.addItem(.separator())

        let numberItem = NSMenuItem(
            title: "显示电量数字", action: #selector(toggleNumber), keyEquivalent: "")
        numberItem.target = self
        numberItem.state = preferences.showBatteryNumber ? .on : .off
        menu.addItem(numberItem)

        let cueItem = NSMenuItem(
            title: "耳机提示动画", action: #selector(toggleHeadphoneCue), keyEquivalent: "")
        cueItem.target = self
        cueItem.state = preferences.headphoneCue ? .on : .off
        menu.addItem(cueItem)

        let loadItem = NSMenuItem(
            title: "显示处理器与内存", action: #selector(toggleLoadBars), keyEquivalent: "")
        loadItem.target = self
        loadItem.state = preferences.showLoadBars ? .on : .off
        menu.addItem(loadItem)

        let animationsItem = NSMenuItem(
            title: "动效", action: #selector(toggleAnimations), keyEquivalent: "")
        animationsItem.target = self
        animationsItem.state = preferences.animationsEnabled ? .on : .off
        menu.addItem(animationsItem)

        menu.addItem(.separator())

        let loginItem = NSMenuItem(
            title: "登录时启动", action: #selector(toggleLoginItem), keyEquivalent: "")
        loginItem.target = self
        loginItem.state = LaunchAtLogin.isEnabled ? .on : .off
        menu.addItem(loginItem)

        menu.addItem(.separator())

        let quit = NSMenuItem(title: "退出 ZzBar", action: #selector(quit), keyEquivalent: "q")
        quit.target = self
        menu.addItem(quit)

        // 临时挂载菜单再点击，避免永久设置 menu 后左键不再触发 action。
        statusItem.menu = menu
        statusItem.button?.performClick(nil)
        statusItem.menu = nil
    }

    @objc private func openPanelFromMenu() {
        guard let button = statusItem.button else { return }
        onPrimaryClick?(button)
    }

    @objc private func toggleNumber() {
        preferences.showBatteryNumber.toggle()
    }

    @objc private func toggleHeadphoneCue() {
        preferences.headphoneCue.toggle()
    }

    @objc private func toggleLoadBars() {
        preferences.showLoadBars.toggle()
    }

    @objc private func toggleAnimations() {
        preferences.animationsEnabled.toggle()
    }

    @objc private func toggleLoginItem() {
        _ = LaunchAtLogin.set(!LaunchAtLogin.isEnabled)
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}
