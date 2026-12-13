import SwiftUI
import ZzBarCore

/// 面板里的细进度条（内存 / 磁盘 / CPU）。高度 3.5pt，圆角，蓝色填充。
struct MetricBar: View {
    let fraction: Double
    var tint: Color = ZTheme.accent

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Capsule().fill(ZTheme.track)
                Capsule()
                    .fill(tint)
                    .frame(width: max(0, min(1, fraction)) * geometry.size.width)
            }
        }
        .frame(height: 3.5)
        .animation(.smooth(duration: 0.45), value: fraction)
        .accessibilityHidden(true)
    }
}

/// 行首的小图标（SF Symbol），统一 12pt、次级白色。
struct RowGlyph: View {
    let symbol: String
    var size: CGFloat = 12

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size, weight: .regular))
            .foregroundStyle(ZTheme.primaryText.opacity(0.85))
            .frame(width: 16, alignment: .center)
            .accessibilityHidden(true)
    }
}

/// 音量滑杆：4pt 轨道、白色圆钮，拖动时跟手、松手轻微归位。
struct VolumeSlider: View {
    @Binding var value: Double
    var onEditingChanged: (Bool) -> Void = { _ in }

    @State private var isDragging = false
    @State private var dragValue: Double = 0

    private var displayValue: Double { min(1, max(0, isDragging ? dragValue : value)) }

    var body: some View {
        GeometryReader { geometry in
            let width = max(1, geometry.size.width)
            let knob: CGFloat = 11
            let travel = max(0, width - knob)

            ZStack(alignment: .leading) {
                Capsule().fill(ZTheme.track).frame(height: 4)
                Capsule()
                    .fill(ZTheme.accent)
                    .frame(width: knob / 2 + travel * displayValue, height: 4)
                Circle()
                    .fill(Color.white)
                    .shadow(color: .black.opacity(0.3), radius: 1.6, y: 0.5)
                    .frame(width: knob, height: knob)
                    .offset(x: travel * displayValue)
            }
            .frame(height: 14)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { gesture in
                        guard travel > 0 else { return }
                        if !isDragging {
                            isDragging = true
                            onEditingChanged(true)
                        }
                        let raw = (gesture.location.x - knob / 2) / travel
                        let next = min(1, max(0, raw))
                        dragValue = next
                        value = next
                    }
                    .onEnded { _ in
                        isDragging = false
                        onEditingChanged(false)
                    }
            )
        }
        .frame(height: 14)
        .animation(isDragging ? nil : .smooth(duration: 0.18), value: value)
        .accessibilityLabel("Volume")
    }
}

/// 开关。只在设置页使用。
struct ZzToggle: View {
    @Binding var isOn: Bool
    var tint: Color = ZTheme.accent

    var body: some View {
        ZStack(alignment: .leading) {
            Capsule(style: .continuous)
                .fill(isOn ? AnyShapeStyle(tint) : AnyShapeStyle(Color.white.opacity(0.16)))
            Circle()
                .fill(Color.white)
                .shadow(color: .black.opacity(0.2), radius: 1.2, y: 0.5)
                .frame(width: 15, height: 15)
                .padding(2)
                .offset(x: isOn ? 13 : 0)
        }
        .frame(width: 32, height: 19)
        .contentShape(Capsule())
        .onTapGesture {
            withAnimation(.spring(response: 0.26, dampingFraction: 0.8)) { isOn.toggle() }
        }
        .accessibilityElement()
        .accessibilityAddTraits(.isButton)
        .accessibilityValue(isOn ? "On" : "Off")
    }
}

/// 行尾的 "›"：提示这一行可以点进系统设置。
struct RowChevron: View {
    var body: some View {
        Image(systemName: "chevron.right")
            .font(.system(size: 9, weight: .semibold))
            .foregroundStyle(ZTheme.tertiaryText)
    }
}

/// 面板底部的文字按钮（Customize / Quit）。
struct FooterButton: View {
    let title: String
    var symbol: String?
    var emphasized: Bool = false
    let action: () -> Void

    @State private var isHovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 3) {
                Text(title)
                    .font(.system(size: 11.5, weight: emphasized ? .medium : .regular))
                if let symbol {
                    Image(systemName: symbol)
                        .font(.system(size: 8, weight: .semibold))
                }
            }
            .foregroundStyle(
                isHovering ? ZTheme.primaryText : (emphasized ? ZTheme.primaryText : ZTheme.secondaryText)
            )
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .background(
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(isHovering ? ZTheme.hover : Color.clear)
            )
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.12)) { isHovering = hovering }
        }
    }
}
