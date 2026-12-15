import AppKit
import Combine
import SwiftUI

/// Wi-Fi 弹窗的窗口外壳：贴菜单栏、跟随内容量高度、点外面或 Esc 关闭。
@MainActor
final class WiFiPopupController: NSObject {

    private let panel: PanelWindow
    private let model: WiFiPopupModel
    private let openSettings: () -> Void
    private let openLocationSettings: () -> Void
    /// 每次弹出时重建。NSGlassEffectView 会缓存挂载瞬间背后的画面，
    /// 复用旧视图会让第二次弹出继续显示上一次的灰底。
    private var hosting: NSHostingView<WiFiPopupView>?

    private var outsideMonitor: Any?
    private var keyMonitor: Any?
    private var pageSink: AnyCancellable?
    private var promptSink: AnyCancellable?
    private weak var anchorButton: NSStatusBarButton?

    var isVisible: Bool { panel.isVisible }

    init(
        model: WiFiPopupModel,
        openSettings: @escaping () -> Void,
        openLocationSettings: @escaping () -> Void
    ) {
        self.model = model
        self.openSettings = openSettings
        self.openLocationSettings = openLocationSettings
        self.panel = PanelWindow(
            contentRect: NSRect(
                x: 0, y: 0,
                width: WiFiPopupTheme.width + WiFiPopupTheme.shadowInset * 2, height: 320)
        )
        super.init()

        pageSink = model.$page
            .dropFirst()
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.resizeToContent() }

        promptSink = model.$prompt
            .dropFirst()
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.resizeToContent() }
    }

    // MARK: - 展示

    func show(relativeTo button: NSStatusBarButton?) {
        anchorButton = button
        model.prepareForPresentation()

        // 先把窗口放到最终位置并恢复不透明，再挂内容：玻璃视图会在进入窗口时
        // 采样当前屏幕，alpha = 0 时挂载会缓存成错误的背面。
        let target = frame(relativeTo: button)
        panel.setFrame(target, display: false)
        panel.alphaValue = 1

        let hosting = NSHostingView(
            rootView: WiFiPopupView(
                model: model, openSettings: openSettings, openLocationSettings: openLocationSettings)
        )
        hosting.autoresizingMask = [.width, .height]
        panel.contentView = hosting
        self.hosting = hosting
        panel.setFrame(target, display: true)

        // 这块菜单要收密码，必须能拿到键盘焦点；菜单栏 App 平时不激活，
        // 这里只在弹出期间激活一次，点外面关闭后焦点还给原来的 App。
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)

        installDismissMonitors()
        model.refresh()
    }

    func hide() {
        guard panel.isVisible else { return }
        removeDismissMonitors()
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.12
            context.timingFunction = CAMediaTimingFunction(name: .easeIn)
            panel.animator().alphaValue = 0
        }
        let work = DispatchWorkItem { [weak self] in
            guard let self, self.panel.alphaValue == 0 else { return }
            self.panel.orderOut(nil)
            // 释放这一轮玻璃，下次弹出重新采样。
            self.panel.contentView = nil
            self.hosting = nil
            // 弹窗期间为了收密码激活过 App，关掉后把焦点还给用户原来的窗口。
            NSApp.deactivate()
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.16, execute: work)
    }

    // MARK: - 尺寸与位置

    private func contentSize() -> NSSize {
        let width = WiFiPopupTheme.width + WiFiPopupTheme.shadowInset * 2
        let probe = NSHostingView(
            rootView: WiFiPopupView(model: model, openSettings: {}, openLocationSettings: {}))
        probe.layoutSubtreeIfNeeded()
        let fitting = probe.fittingSize.height
        let height = fitting > 60 ? fitting : 200
        return NSSize(width: width, height: min(height, 560))
    }

    private func frame(relativeTo button: NSStatusBarButton?) -> NSRect {
        let size = contentSize()
        var anchor: NSRect?
        var screen: NSScreen?

        if let button, let buttonWindow = button.window {
            anchor = buttonWindow.convertToScreen(button.convert(button.bounds, to: nil))
            screen = buttonWindow.screen
        } else {
            screen = NSScreen.main
        }

        let visible = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        var x: CGFloat
        if let anchor {
            x = anchor.midX - size.width / 2
        } else {
            x = visible.maxX - size.width - 8
        }
        x = min(max(visible.minX + 8, x), visible.maxX - size.width - 8)

        let y = max(visible.minY + 8, visible.maxY - size.height + WiFiPopupTheme.shadowInset - 4)
        return NSRect(x: x, y: y, width: size.width, height: size.height)
    }

    private func resizeToContent(animated: Bool = true) {
        guard panel.alphaValue > 0 || !animated else { return }
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            let target = self.frame(relativeTo: self.anchorButton)
            guard abs(self.panel.frame.height - target.height) > 0.5 else { return }
            var frame = target
            // 高度变化时保持顶边不动，视觉上是向下展开而不是整块往上跳。
            frame.origin.y = target.maxY - target.height
            guard animated else {
                self.panel.setFrame(frame, display: true)
                return
            }
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.16
                context.timingFunction = CAMediaTimingFunction(name: .easeOut)
                self.panel.animator().setFrame(frame, display: true)
            }
        }
    }

    // MARK: - 关闭策略

    private func installDismissMonitors() {
        if outsideMonitor == nil {
            outsideMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) {
                [weak self] _ in
                Task { @MainActor in
                    guard let self else { return }
                    // 合成点击 / 首次点击偶尔会同时被全局监听看到；落在自己窗口里的一律不算"外面"。
                    if self.panel.frame.contains(NSEvent.mouseLocation) { return }

                    // 等激活状态落定：点到别的 App 或桌面时 NSApp 会失活，
                    // 这是最可靠的外点信号；只看定位授权状态会把弹窗永久卡住
                    // （授权还没决定时，用户点外面永远关不掉）。
                    try? await Task.sleep(nanoseconds: 120_000_000)
                    guard self.panel.isVisible else { return }

                    if !NSApp.isActive {
                        self.hide()
                        return
                    }

                    // App 仍是激活状态，说明点在系统弹层（例如定位授权框）上，别误关。
                    if self.model.prompt != nil {
                        self.model.cancelPassword()
                    } else if LocationGate.shared.status != .notDetermined {
                        self.hide()
                    }
                }
            }
        }
        if keyMonitor == nil {
            keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
                guard event.keyCode == 53 else { return event }
                guard let self else { return event }
                MainActor.assumeIsolated {
                    if self.model.prompt != nil {
                        self.model.cancelPassword()
                    } else {
                        self.hide()
                    }
                }
                return nil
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
}
