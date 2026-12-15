import AppKit
import SwiftUI

/// 弹窗底板：macOS 26 起用系统的 Liquid Glass（`NSGlassEffectView`），
/// 背后内容会模糊透出来，和系统点 Wi-Fi 出来的那块菜单同材质；
/// 低版本退回 `NSVisualEffectView` 的 popover 材质。
struct GlassPlate: NSViewRepresentable {
    var cornerRadius: CGFloat
    /// 玻璃的着色；nil 表示使用系统玻璃本身的颜色（浅色下更接近系统弹窗）。
    var tint: NSColor?
    var style: GlassStyle = .regular

    enum GlassStyle {
        case regular
        case clear
    }

    func makeNSView(context: Context) -> NSView {
        if #available(macOS 26.0, *) {
            let glass = NSGlassEffectView()
            glass.cornerRadius = cornerRadius
            glass.tintColor = tint
            glass.style = style == .clear ? .clear : .regular
            return glass
        }
        let effect = NSVisualEffectView()
        effect.material = .popover
        effect.blendingMode = .behindWindow
        effect.state = .active
        effect.wantsLayer = true
        effect.layer?.cornerRadius = cornerRadius
        effect.layer?.cornerCurve = .continuous
        effect.layer?.masksToBounds = true
        return effect
    }

    func updateNSView(_ view: NSView, context: Context) {
        if #available(macOS 26.0, *), let glass = view as? NSGlassEffectView {
            glass.cornerRadius = cornerRadius
            glass.tintColor = tint
            glass.style = style == .clear ? .clear : .regular
        } else if let effect = view as? NSVisualEffectView {
            effect.layer?.cornerRadius = cornerRadius
        }
    }
}
