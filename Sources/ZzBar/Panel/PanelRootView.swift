import AppKit
import SwiftUI
import ZzBarCore

/// 弹出面板。版式对齐参考：三行带进度条的指标 + Wi-Fi / Battery / Volume + Customize / Quit。
struct PanelRootView: View {
    @ObservedObject var model: PanelModel
    @ObservedObject var preferences: Preferences
    let actions: PanelActions

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    private var animate: Bool { preferences.animationsEnabled && !reduceMotion }

    var body: some View {
        panel
            .padding(ZTheme.shadowInset)
            .frame(width: ZTheme.panelWidth + ZTheme.shadowInset * 2)
    }

    private var panel: some View {
        ZStack {
            // 两页只渲染一页：不参与布局的那一页会偷偷把高度撑大。
            if model.showsSettings {
                SettingsSheet(preferences: preferences, animate: animate)
                    .transition(.opacity)
            } else {
                rows
                    .transition(.opacity)
            }
        }
        // 只让内容淡入，玻璃底板保持静止：给 NSGlassEffectView 套缩放/透明度
        // 会让它在第一帧采样到错误的背面，看起来像一块死灰色的矩形。
        .opacity(model.isPresented || !animate ? 1 : 0)
        .animation(
            animate ? .easeOut(duration: 0.14) : nil, value: model.isPresented
        )
        .padding(.horizontal, 14)
        .padding(.top, 12)
        .padding(.bottom, 10)
        .frame(width: ZTheme.panelWidth)
        .background(
            // 深色下用深色着色保证白字可读；浅色下交给系统玻璃本身的颜色，
            // 不再叠白色 tint，避免变成一块白板。
            GlassPlate(
                cornerRadius: ZTheme.panelRadius,
                tint: colorScheme == .dark ? ZTheme.panelTintDark : nil,
                style: .regular)
        )
        .overlay(
            RoundedRectangle(cornerRadius: ZTheme.panelRadius, style: .continuous)
                .strokeBorder(ZTheme.stroke, lineWidth: 1)
        )
        // 用 SwiftUI 的 .shadow 会把整块玻璃（含 NSGlassEffectView）离屏栅格化，
        // 玻璃就不再透出壁纸，只剩一块不透明底板 + 外面一圈阴影晕染。
        // 阴影交给窗口本身（PanelWindow.hasShadow），这里只做圆角裁切。
        .clipShape(RoundedRectangle(cornerRadius: ZTheme.panelRadius, style: .continuous))
    }

    // MARK: - 内容

    private var rows: some View {
        let metrics = model.snapshot.metrics
        return VStack(alignment: .leading, spacing: 0) {
            metricRow(
                symbol: "memorychip",
                title: "内存",
                value: DisplayFormat.percentValue(metrics.memoryFraction),
                fraction: metrics.memoryFraction,
                caption: DisplayFormat.usageCaption(
                    used: Double(metrics.memoryUsed), total: Double(metrics.memoryTotal))
            )

            Spacer().frame(height: ZTheme.rowSpacing)

            metricRow(
                symbol: "internaldrive",
                title: "存储",
                value: DisplayFormat.percentValue(metrics.diskFraction),
                fraction: metrics.diskFraction,
                caption: DisplayFormat.usageCaption(
                    used: Double(metrics.diskUsed), total: Double(metrics.diskTotal))
            )

            Spacer().frame(height: ZTheme.rowSpacing)

            metricRow(
                symbol: "cpu",
                title: "处理器",
                value: DisplayFormat.percentValue(metrics.cpuLoad),
                fraction: metrics.cpuLoad,
                caption: nil
            )

            divider.padding(.vertical, 10)

            valueRow(
                symbol: "wifi",
                title: "无线局域网",
                trailing: DisplayFormat.wifiTrailing(model.snapshot.wifi),
                chevron: true,
                action: actions.showWiFiMenu
            )

            Spacer().frame(height: 9)

            batteryRow

            Spacer().frame(height: 9)

            volumeRow

            divider.padding(.vertical, 8)

            footer
        }
    }

    private func metricRow(
        symbol: String,
        title: String,
        value: String,
        fraction: Double,
        caption: String?
    ) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 7) {
                RowGlyph(symbol: symbol)
                Text(title)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(ZTheme.primaryText)
                Spacer(minLength: 6)
                Text(value)
                    .font(.system(size: 11.5))
                    .monospacedDigit()
                    .foregroundStyle(ZTheme.secondaryText)
                    .contentTransition(.numericText())
            }
            .frame(height: 17)

            MetricBar(fraction: fraction)
                .padding(.leading, 23)
                .padding(.top, 5)

            if let caption {
                Text(caption)
                    .font(.system(size: 10))
                    .foregroundStyle(ZTheme.secondaryText)
                    .padding(.leading, 23)
                    .padding(.top, 5)
            }
        }
    }

    private func valueRow(
        symbol: String,
        title: String,
        trailing: String,
        chevron: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 7) {
                RowGlyph(symbol: symbol)
                Text(title)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(ZTheme.primaryText)
                Spacer(minLength: 6)
                Text(trailing)
                    .font(.system(size: 11.5))
                    .foregroundStyle(ZTheme.secondaryText)
                    .lineLimit(1)
                if chevron { RowChevron() }
            }
            .frame(height: 19)
            .contentShape(Rectangle())
        }
        .buttonStyle(PanelRowButtonStyle())
    }

    private var batteryRow: some View {
        Button(action: actions.openBatterySettings) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 7) {
                    RowGlyph(
                        symbol: GlyphSemantics.batterySymbol(
                            percent: model.snapshot.battery.percent,
                            charging: model.snapshot.battery.isCharging))
                    Text("电池")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(ZTheme.primaryText)
                    Spacer(minLength: 6)
                    Text(model.snapshot.battery.percent.map { "\($0)%" } ?? "—")
                        .font(.system(size: 11.5))
                        .monospacedDigit()
                        .foregroundStyle(ZTheme.secondaryText)
                }
                .frame(height: 17)

                Text(DisplayFormat.batteryCaption(model.snapshot.battery))
                    .font(.system(size: 10))
                    .foregroundStyle(ZTheme.secondaryText)
                    .padding(.leading, 23)
                    .padding(.top, 2)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(PanelRowButtonStyle())
    }

    private var volumeRow: some View {
        HStack(spacing: 7) {
            RowGlyph(
                symbol: model.snapshot.volume.isMuted
                    ? "speaker.slash.fill" : "speaker.wave.2.fill")
            VolumeSlider(
                value: Binding(
                    get: { model.snapshot.volume.level },
                    set: { actions.setVolume($0) }
                )
            )
            .frame(width: 78)
            Text("\(model.snapshot.volume.percent)%")
                .font(.system(size: 11.5))
                .monospacedDigit()
                .foregroundStyle(ZTheme.secondaryText)
                .frame(width: 32, alignment: .trailing)
            Button(action: actions.openSoundSettings) {
                RowChevron()
            }
            .buttonStyle(.plain)
        }
        .frame(height: 19)
    }

    private var divider: some View {
        Rectangle()
            .fill(ZTheme.divider)
            .frame(height: 1)
    }

    private var footer: some View {
        HStack(spacing: 4) {
            FooterButton(title: "自定义", symbol: "chevron.down") {
                withAnimation(animate ? .spring(response: 0.28, dampingFraction: 0.88) : nil) {
                    model.showsSettings.toggle()
                }
            }
            Spacer(minLength: 0)
            FooterButton(title: "退出", action: actions.quit)
        }
        .padding(.horizontal, -6)
    }
}

/// 整行可点的同时保留 hover 反馈，但不改变布局。
struct PanelRowButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}

// MARK: - 偏好页

/// 覆盖在内容上的偏好列表，尺寸与内容区一致，不引起窗口重排。
struct SettingsSheet: View {
    @ObservedObject var preferences: Preferences
    let animate: Bool

    @State private var launchAtLogin = LaunchAtLogin.isEnabled
    @State private var loginError: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            row("电量数字", isOn: $preferences.showBatteryNumber)
            row("处理器与内存", isOn: $preferences.showLoadBars)
            row("大图标", isOn: $preferences.largerIcon)
            row("耳机提示动画", isOn: $preferences.headphoneCue)
            row("动效", isOn: $preferences.animationsEnabled)
            row("登录时启动", isOn: Binding(get: { launchAtLogin }, set: setLogin))

            if let loginError {
                Text(loginError)
                    .font(.system(size: 9.5))
                    .foregroundStyle(.orange)
                    .lineLimit(2)
            }

            Rectangle()
                .fill(ZTheme.divider)
                .frame(height: 1)
                .padding(.top, 3)

            HStack(spacing: 6) {
                Text("面板")
                    .font(.system(size: 10.5))
                    .foregroundStyle(ZTheme.secondaryText)
                Text("⌃⌥Z")
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .foregroundStyle(ZTheme.primaryText)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1.5)
                    .background(
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(ZTheme.track)
                    )
                Spacer()
                Text("版本 \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "dev")")
                    .font(.system(size: 10))
                    .foregroundStyle(ZTheme.tertiaryText)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 196, alignment: .topLeading)
    }

    private func row(_ title: String, isOn: Binding<Bool>) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 12))
                .foregroundStyle(ZTheme.primaryText)
            Spacer()
            ZzToggle(isOn: isOn)
        }
        .frame(height: 19)
        .contentShape(Rectangle())
        .onTapGesture {
            withAnimation(animate ? .spring(response: 0.26, dampingFraction: 0.8) : nil) {
                isOn.wrappedValue.toggle()
            }
        }
    }

    private func setLogin(_ enabled: Bool) {
        switch LaunchAtLogin.set(enabled) {
        case .success:
            launchAtLogin = LaunchAtLogin.isEnabled
            loginError =
                LaunchAtLogin.isEnabled ? nil : "请到「系统设置 › 通用 › 登录项」里允许"
        case .failure(let error):
            launchAtLogin = LaunchAtLogin.isEnabled
            loginError = error.localizedDescription
        }
    }
}
