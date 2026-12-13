import SwiftUI

/// 面板的视觉常量。取值对齐参考设计：近黑底、系统蓝、白色主文本、灰色辅文本。
enum ZTheme {
    static let panelWidth: CGFloat = 300
    static let panelRadius: CGFloat = 13
    static let shadowInset: CGFloat = 24

    /// #0A84FF —— 与 macOS 强调色一致。
    static let accent = Color(red: 0.04, green: 0.52, blue: 1.0)

    static let primaryText = Color.white.opacity(0.94)
    static let secondaryText = Color.white.opacity(0.56)
    static let tertiaryText = Color.white.opacity(0.36)

    static let track = Color.white.opacity(0.13)
    static let divider = Color.white.opacity(0.09)
    static let hover = Color.white.opacity(0.07)

    static let rowSpacing: CGFloat = 11
}
