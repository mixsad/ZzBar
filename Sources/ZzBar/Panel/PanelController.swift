import AppKit
import Combine
import SwiftUI
import ZzBarCore

/// 无边框浮层。不进入 Dock、不抢焦点层级，跟随菜单栏位于 statusBar 层。
final class PanelWindow: NSPanel {
    init(contentRect: NSRect) {
        super.init(
            contentRect: contentRect,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        isFloatingPanel = true
        level = .statusBar
        backgroundColor = .clear
        isOpaque = false
        hasShadow = true
        isMovable = false
        isMovableByWindowBackground = false
        hidesOnDeactivate = false
        animationBehavior = .none
        becomesKeyOnlyIfNeeded = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

/// 面板的显示、定位、动画与关闭策略。
@MainActor
final class PanelController: NSObject, NSWindowDelegate {

    private let panel: PanelWindow
    private let model: PanelModel
    private let preferences: Preferences
    /// 每次弹出时重建。`NSGlassEffectView` 会缓存挂载瞬间背后的画面，
    /// 如果它跟着窗口在屏幕外创建，第一次弹出就会是一块不透明的死色。
    private var hosting: NSHostingView<PanelRootView>?
    private let onRefresh: () -> Void
    private let actions: PanelActions

    private var outsideMonitor: Any?
    private var keyMonitor: Any?
    private var refreshTimer: Timer?
    private var pendingHide: DispatchWorkItem?
    private var settingsSink: AnyCancellable?
    private var wifiPopup: WiFiPopupController?
    private weak var lastButton: NSStatusBarButton?

    init(
        model: PanelModel,
        preferences: Preferences,
        actions: PanelActions,
        onRefresh: @escaping () -> Void
    ) {
        self.model = model
        self.preferences = preferences
        self.onRefresh = onRefresh
        self.actions = actions
        self.panel = PanelWindow(contentRect: NSRect(x: 0, y: 0, width: 392, height: 380))
        super.init()

        panel.delegate = self
        observePageChanges()
    }

    /// 主面板与设置页高度差很大，翻页时把窗口收放一次，避免留下空白区。
    private func observePageChanges() {
        settingsSink = model.$showsSettings
            .dropFirst()
            .removeDuplicates()
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.resizeToContent()
            }
    }

    private func resizeToContent() {
        guard panel.alphaValue > 0 else { return }
        // 让 SwiftUI 先完成这一页的布局，再量尺寸。
        DispatchQueue.main.async { [weak self] in
            guard let self, self.panel.alphaValue > 0 else { return }
            let size = self.contentSize()
            var frame = self.panel.frame
            guard abs(frame.height - size.height) > 0.5 else { return }
            frame.origin.y += frame.height - size.height
            frame.size = size
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.18
                context.timingFunction = CAMediaTimingFunction(name: .easeOut)
                self.panel.animator().setFrame(frame, display: true)
            }
        }
    }

    var isVisible: Bool { panel.isVisible }

    func update(snapshot: BarSnapshot) {
        model.snapshot = snapshot
    }

    // MARK: - 展示

    func toggle(relativeTo button: NSStatusBarButton) {
        lastButton = button
        wifiPopup?.hide()
        if panel.isVisible {
            hide()
            return
        }
        present(attachedFrame(button: button))
    }

    /// 点面板里的 Wi-Fi 行：收起主面板，在同一个位置拉起复刻系统的 Wi-Fi 菜单。
    func showWiFiMenu() {
        hide()
        let popup = wifiPopup ?? makeWiFiPopup()
        wifiPopup = popup
        if popup.isVisible {
            popup.hide()
            return
        }
        popup.show(relativeTo: lastButton)
    }

    private func makeWiFiPopup() -> WiFiPopupController {
        let model = WiFiPopupModel()
        model.onStateChanged = { [weak self] in
            guard let self else { return }
            self.onRefresh()
        }
        return WiFiPopupController(
            model: model,
            openSettings: actions.openWiFiSettings,
            openLocationSettings: actions.openLocationSettings
        )
    }

    /// 菜单栏被占满 / 条目被折叠时的兜底入口（⌃⌥Z）。
    /// 它仍然贴着菜单栏右端展开，不跟着鼠标走——外观与点图标完全一致。
    func showAttachedToMenuBar() {
        if panel.isVisible {
            hide()
            return
        }
        present(attachedFrame(button: nil))
    }

    func hide() {
        guard panel.isVisible else { return }
        removeDismissMonitors()
        stopRefreshTimer()
        model.isPresented = false
        model.showsSettings = false

        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.14
            context.timingFunction = CAMediaTimingFunction(name: .easeIn)
            panel.animator().alphaValue = 0
        }

        let work = DispatchWorkItem { [weak self] in
            guard let self, !self.model.isPresented else { return }
            self.panel.orderOut(nil)
            // 释放这一轮玻璃，下次弹出重新采样。
            self.panel.contentView = nil
            self.hosting = nil
        }
        pendingHide = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2, execute: work)
    }

    // MARK: - 定位

    /// 面板高度随页面内容变化。NSHostingView 的 fittingSize 会回读当前窗口尺寸，
    /// 所以每次都用一个没有 frame 的探针视图去量 SwiftUI 的理想高度。
    private func contentSize() -> NSSize {
        let width = ZTheme.panelWidth + ZTheme.shadowInset * 2
        let probe = NSHostingView(
            rootView: PanelRootView(model: model, preferences: preferences, actions: actions)
        )
        probe.layoutSubtreeIfNeeded()
        let fitting = probe.fittingSize.height
        let height = fitting >= 100 ? fitting : 380
        return NSSize(width: width, height: height)
    }

    /// 卡片永远挂在菜单栏下沿：点图标时对齐图标，图标不可见时贴屏幕右上角。
    /// 面板四周有 `shadowInset` 的透明阴影区，所以窗口坐标要把它抵掉，卡片本体才贴着菜单栏。
    private func attachedFrame(button: NSStatusBarButton?) -> NSRect {
        let size = contentSize()
        var anchor: NSRect?
        let screen: NSScreen?

        if let button, let buttonWindow = button.window, let buttonScreen = buttonWindow.screen {
            anchor = buttonWindow.convertToScreen(button.convert(button.bounds, to: nil))
            screen = buttonScreen
        } else {
            screen = NSScreen.main
        }

        let visible = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        let menuBarBottom = visible.maxY

        var x: CGFloat
        if let anchor {
            x = anchor.midX - size.width / 2
        } else {
            x = visible.maxX - size.width - 8
        }
        x = min(max(visible.minX + 8, x), visible.maxX - size.width - 8)

        // 卡片顶端离菜单栏 4 pt；窗口比卡片高 `shadowInset`，所以再加回去。
        let y = max(visible.minY + 8, menuBarBottom - size.height + ZTheme.shadowInset - 4)
        return NSRect(x: x, y: y, width: size.width, height: size.height)
    }

    private func present(_ frame: NSRect) {
        pendingHide?.cancel()
        pendingHide = nil

        model.isPresented = false
        model.showsSettings = false

        // 先把窗口放到最终位置并恢复不透明，再挂内容：
        // 1. 玻璃视图第一次进入窗口时就会采样当前屏幕，而不是 0,0 处的空白画面；
        // 2. 上一次 hide() 把窗口 alpha 淡到 0，如果在 alpha = 0 时挂载新的
        //    NSGlassEffectView，它会缓存"看不见时"的背面，第二次弹出就发灰。
        panel.setFrame(frame, display: false)
        panel.alphaValue = 1

        let hosting = NSHostingView(
            rootView: PanelRootView(model: model, preferences: preferences, actions: actions)
        )
        hosting.autoresizingMask = [.width, .height]
        panel.contentView = hosting
        self.hosting = hosting
        panel.setFrame(frame, display: true)

        // 窗口本身不要做 alpha 淡入，淡入交给 SwiftUI 的内容透明度。
        // 不激活整个 App：它是菜单栏的下拉层，不该把当前应用的焦点抢走。
        panel.makeKeyAndOrderFront(nil)

        // 下一帧再翻状态，让 SwiftUI 的 scale/opacity 转场真正跑起来。
        DispatchQueue.main.async { [weak self] in
            self?.model.isPresented = true
        }

        // 开发用：`ZZBAR_DEBUG_SETTINGS=1` 启动时直接展开设置页，方便出文档截图。
        if ProcessInfo.processInfo.environment["ZZBAR_DEBUG_SETTINGS"] == "1" {
            model.showsSettings = true
        }

        installDismissMonitors()
        startRefreshTimer()
        onRefresh()
    }

    // MARK: - 关闭策略

    private func installDismissMonitors() {
        if outsideMonitor == nil {
            outsideMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) {
                [weak self] _ in
                Task { @MainActor in self?.hide() }
            }
        }
        if keyMonitor == nil {
            keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
                if event.keyCode == 53 {  // esc
                    self?.hide()
                    return nil
                }
                return event
            }
        }
    }

    private func removeDismissMonitors() {
        if let outsideMonitor {
            NSEvent.removeMonitor(outsideMonitor)
            self.outsideMonitor = nil
        }
        if let keyMonitor {
            NSEvent.removeMonitor(keyMonitor)
            self.keyMonitor = nil
        }
    }

    // MARK: - 打开期间的轻量刷新

    private func startRefreshTimer() {
        guard refreshTimer == nil else { return }
        let timer = Timer(
            timeInterval: 2, target: self, selector: #selector(tick), userInfo: nil, repeats: true)
        timer.tolerance = 0.4
        RunLoop.main.add(timer, forMode: .common)
        refreshTimer = timer
    }

    private func stopRefreshTimer() {
        refreshTimer?.invalidate()
        refreshTimer = nil
    }

    @objc private func tick() {
        onRefresh()
    }

    // MARK: - NSWindowDelegate

    func windowDidResignKey(_ notification: Notification) {
        hide()
    }
}
