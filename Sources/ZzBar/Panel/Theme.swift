import AppKit
import SwiftUI

/// 面板的视觉常量。取值随系统外观在浅色与深色之间自动切换。
enum ZTheme {
    static let panelWidth: CGFloat = 300
    static let panelRadius: CGFloat = 13
    static let shadowInset: CGFloat = 24

    /// #0A84FF —— 与 macOS 强调色一致。
    static let accent = Color(red: 0.04, green: 0.52, blue: 1.0)

    static let primaryText = dynamic(
        dark: NSColor.white.withAlphaComponent(0.94),
        light: NSColor(calibratedWhite: 0.07, alpha: 0.95))
    static let secondaryText = dynamic(
        dark: NSColor.white.withAlphaComponent(0.56),
        light: NSColor(calibratedWhite: 0.30, alpha: 1))
    static let tertiaryText = dynamic(
        dark: NSColor.white.withAlphaComponent(0.36),
        light: NSColor(calibratedWhite: 0.47, alpha: 1))

    static let track = dynamic(
        dark: NSColor.white.withAlphaComponent(0.13),
        light: NSColor.black.withAlphaComponent(0.12))
    static let divider = dynamic(
        dark: NSColor.white.withAlphaComponent(0.09),
        light: NSColor.black.withAlphaComponent(0.08))
    static let hover = dynamic(
        dark: NSColor.white.withAlphaComponent(0.07),
        light: NSColor.black.withAlphaComponent(0.05))
    static let stroke = dynamic(
        dark: NSColor.white.withAlphaComponent(0.07),
        light: NSColor.black.withAlphaComponent(0.09))
    static let fieldFill = dynamic(
        dark: NSColor.white.withAlphaComponent(0.10),
        light: NSColor.black.withAlphaComponent(0.06))
    static let sheetFill = dynamic(
        dark: NSColor(calibratedWhite: 0.145, alpha: 1),
        light: NSColor(calibratedWhite: 0.99, alpha: 1))

    /// 玻璃着色是 NSColor，由视图按当前 colorScheme 选一个具体值传进去。
    static let panelTintDark = NSColor(calibratedWhite: 0.04, alpha: 0.55)
    static let popoverTintDark = NSColor(calibratedWhite: 0.04, alpha: 0.50)

    static let rowSpacing: CGFloat = 11

    private static func dynamic(dark: NSColor, light: NSColor) -> Color {
        Color(
            nsColor: NSColor(name: nil) { appearance in
                appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? dark : light
            })
    }
}
