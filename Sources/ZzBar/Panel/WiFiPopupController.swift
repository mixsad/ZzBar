import AppKit
import Combine
import SwiftUI

/// Wi-Fi 弹窗的窗口外壳：贴菜单栏、跟随内容量高度、点外面或 Esc 关闭。
@MainActor
final class WiFiPopupController: NSObject {

    private let panel: PanelWindow
    private let model: WiFiPopupModel
    private let hosting: NSHostingView<WiFiPopupView>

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
        self.hosting = NSHostingView(
            rootView: WiFiPopupView(
                model: model, openSettings: openSettings, openLocationSettings: openLocationSettings)
        )
        self.panel = PanelWindow(
            contentRect: NSRect(
                x: 0, y: 0,
                width: WiFiPopupTheme.width + WiFiPopupTheme.shadowInset * 2, height: 320)
        )
        super.init()

        hosting.autoresizingMask = [.width, .height]
        panel.contentView = hosting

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
        panel.setFrame(frame(relativeTo: button), display: true)
        resizeToContent(animated: false)
        panel.alphaValue = 0
        // 这块菜单要收密码，必须能拿到键盘焦点；菜单栏 App 平时不激活，
        // 这里只在弹出期间激活一次，点外面关闭后焦点还给原来的 App。
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)

        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.16
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panel.animator().alphaValue = 1
        }

        installDismissMonitors()
        model.prepareForPresentation()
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
                    // 系统定位授权框是另一个进程的窗口，点它会被当成"点了外面"。
                    // 授权还没决定时别关菜单，免得用户刚点完"允许"菜单就没了。
                    if LocationGate.shared.status == .notDetermined { return }
                    // 合成点击 / 首次点击偶尔会同时被全局监听看到；落在自己窗口里的一律不算"外面"。
                    if self.panel.frame.contains(NSEvent.mouseLocation) { return }
                    if self.model.prompt != nil {
                        self.model.cancelPassword()
                    } else {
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
