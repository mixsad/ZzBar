import AppKit

// 纯菜单栏应用：没有主窗口，也不出现在 Dock 里（Info.plist 中 LSUIElement=1）。
MainActor.assumeIsolated {
    if IconExporter.runIfRequested() {
        exit(0)
    }

    let application = NSApplication.shared
    let delegate = AppDelegate()
    application.delegate = delegate
    application.setActivationPolicy(.accessory)
    application.run()
}
