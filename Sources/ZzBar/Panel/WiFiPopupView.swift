import SwiftUI
import ZzBarCore

/// Wi-Fi 弹窗：版式复刻系统在菜单栏点 Wi-Fi 图标出来的那块菜单
/// （标题 + 开关 / 已知网络 / 其他网络 / Wi-Fi 设置）。
struct WiFiPopupView: View {
    @ObservedObject var model: WiFiPopupModel
    let openSettings: () -> Void
    let openLocationSettings: () -> Void

    var body: some View {
        ZStack {
            card
            if let prompt = model.prompt {
                RoundedRectangle(cornerRadius: WiFiPopupTheme.radius, style: .continuous)
                    .fill(Color.black.opacity(0.38))
                PasswordSheet(model: model, prompt: prompt)
                    .transition(.opacity.combined(with: .scale(scale: 0.96)))
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: WiFiPopupTheme.radius, style: .continuous))
        .padding(WiFiPopupTheme.shadowInset)
        .frame(width: WiFiPopupTheme.width + WiFiPopupTheme.shadowInset * 2)
        .animation(.easeOut(duration: 0.14), value: model.prompt)
    }

    private var card: some View {
        VStack(spacing: 0) {
            header
            divider
            if model.isOn {
                if model.page == .main {
                    mainPage
                } else {
                    otherPage
                }
            } else {
                Text("无线局域网已关闭")
                    .font(.system(size: 12))
                    .foregroundStyle(ZTheme.secondaryText)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 14)
            }
            divider
            settingsRow
        }
        .frame(width: WiFiPopupTheme.width)
        .background(
            GlassPlate(
                cornerRadius: WiFiPopupTheme.radius,
                tint: NSColor(calibratedWhite: 0.04, alpha: 0.50),
                style: .regular
            )
        )
        .overlay(
            RoundedRectangle(cornerRadius: WiFiPopupTheme.radius, style: .continuous)
                .strokeBorder(Color.white.opacity(0.08), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.45), radius: 18, y: 8)
        .clipShape(RoundedRectangle(cornerRadius: WiFiPopupTheme.radius, style: .continuous))
    }

    // MARK: - 头部

    private var header: some View {
        HStack(spacing: 8) {
            Text("无线局域网")
                .font(.system(size: 13.5, weight: .semibold))
                .foregroundStyle(ZTheme.primaryText)

            if model.isScanning {
                ScanningDot()
            }

            Spacer(minLength: 8)

            WiFiToggle(isOn: model.isOn) { model.setPower(!model.isOn) }
        }
        .padding(.horizontal, 16)
        .frame(height: 48)
    }

    private var divider: some View {
        Rectangle()
            .fill(Color.white.opacity(0.08))
            .frame(height: 1)
    }

    // MARK: - 主页

    private var mainPage: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let error = model.errorText {
                errorRow(error)
            }

            if model.needsLocationAccess {
                locationHintRow
            }

            if !model.hotspotNetworks.isEmpty {
                sectionLabel("个人热点")
                ForEach(model.hotspotNetworks) { network in
                    networkRow(
                        network, showsChevron: false, showsSignal: true, showsLock: false,
                        symbol: "link")
                }
            }

            if !model.knownNetworks.isEmpty {
                sectionLabel("已知网络")
                ForEach(model.knownNetworks) { network in
                    networkRow(network, showsChevron: false)
                }
            }

            otherNetworksRow

            if model.knownNetworks.isEmpty && model.isScanning {
                scanningRow
            }
        }
        .padding(.bottom, 4)
    }

    private var locationHintRow: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("允许访问定位，才能看到附近网络的名称。")
                .font(.system(size: 11))
                .foregroundStyle(ZTheme.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
            Button("打开定位设置…", action: openLocationSettings)
                .buttonStyle(SheetButtonStyle())
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
    }

    private var otherNetworksRow: some View {
        Button {
            model.page = .other
        } label: {
            HStack(spacing: 8) {
                Text("其他网络")
                    .font(.system(size: 13))
                    .foregroundStyle(ZTheme.primaryText)
                Spacer(minLength: 8)
                RowChevron()
            }
            .padding(.horizontal, 16)
            .frame(height: 40)
            .contentShape(Rectangle())
        }
        .buttonStyle(MenuRowButtonStyle())
    }

    // MARK: - 其他网络页

    private var otherPage: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                model.page = .main
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(ZTheme.secondaryText)
                    Text("其他网络")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(ZTheme.primaryText)
                    Spacer(minLength: 8)
                }
                .padding(.horizontal, 12)
                .frame(height: 36)
                .contentShape(Rectangle())
            }
            .buttonStyle(MenuRowButtonStyle())

            if model.otherNetworks.isEmpty {
                Text(model.isScanning ? "正在扫描…" : "未发现网络")
                    .font(.system(size: 12))
                    .foregroundStyle(ZTheme.secondaryText)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(model.otherNetworks) { network in
                            networkRow(network, showsChevron: false, showsSignal: true)
                        }
                    }
                }
                .frame(maxHeight: 260)
            }
        }
        .padding(.bottom, 4)
    }

    // MARK: - 行

    private func networkRow(
        _ network: WiFiNetworkInfo,
        showsChevron: Bool,
        showsSignal: Bool = false,
        showsLock: Bool = true,
        symbol: String = "wifi"
    ) -> some View {
        let isConnected = network.ssid == model.connectedSSID
        let isBusy = network.ssid == model.busySSID

        return Button {
            model.select(network)
        } label: {
            HStack(spacing: 10) {
                ZStack {
                    Circle()
                        .fill(isConnected ? ZTheme.accent : Color.white.opacity(0.14))
                        .frame(width: 26, height: 26)
                    Image(systemName: symbol)
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(isConnected ? Color.white : ZTheme.primaryText.opacity(0.9))
                }

                Text(network.ssid)
                    .font(.system(size: 13))
                    .foregroundStyle(ZTheme.primaryText)
                    .lineLimit(1)
                    .truncationMode(.middle)

                Spacer(minLength: 8)

                if isBusy {
                    ScanningDot()
                } else {
                    if let band = network.bandLabel, showsSignal {
                        Text(band)
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(ZTheme.tertiaryText)
                    }
                    if showsSignal {
                        SignalBars(active: network.signalBars)
                    }
                    if !network.isOpen && showsLock {
                        Image(systemName: "lock.fill")
                            .font(.system(size: 10))
                            .foregroundStyle(ZTheme.tertiaryText)
                    }
                    if showsChevron { RowChevron() }
                }
            }
            .padding(.horizontal, 12)
            .frame(height: 40)
            .contentShape(Rectangle())
        }
        .buttonStyle(MenuRowButtonStyle())
        .help(network.isOpen ? network.ssid : "\(network.ssid)（加密）")
    }

    private var scanningRow: some View {
        HStack(spacing: 8) {
            ScanningDot()
            Text("正在扫描…")
                .font(.system(size: 12))
                .foregroundStyle(ZTheme.secondaryText)
            Spacer()
        }
        .padding(.horizontal, 16)
        .frame(height: 36)
    }

    private func sectionLabel(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 11))
            .foregroundStyle(Color.white.opacity(0.42))
            .padding(.horizontal, 16)
            .padding(.top, 9)
            .padding(.bottom, 3)
    }

    private func errorRow(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 11))
            .foregroundStyle(Color.red.opacity(0.9))
            .lineLimit(2)
            .padding(.horizontal, 16)
            .padding(.top, 8)
    }

    // MARK: - 底部

    private var settingsRow: some View {
        Button(action: openSettings) {
            HStack {
                Text("无线局域网设置…")
                    .font(.system(size: 13))
                    .foregroundStyle(ZTheme.primaryText)
                Spacer()
            }
            .padding(.horizontal, 16)
            .frame(height: 42)
            .contentShape(Rectangle())
        }
        .buttonStyle(MenuRowButtonStyle())
    }
}

// MARK: - 密码

private struct PasswordSheet: View {
    @ObservedObject var model: WiFiPopupModel
    let prompt: WiFiPopupModel.PasswordPrompt
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("请输入“\(prompt.ssid)”的密码")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(ZTheme.primaryText)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)

            SecureField("密码", text: $model.password)
                .textFieldStyle(.plain)
                .font(.system(size: 12))
                .foregroundStyle(ZTheme.primaryText)
                .padding(.horizontal, 8)
                .frame(height: 26)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(Color.white.opacity(0.1))
                )
                .focused($focused)
                .onSubmit { model.confirmPassword() }
                .padding(.top, 10)

            HStack(spacing: 8) {
                Spacer()
                Button("取消") { model.cancelPassword() }
                    .buttonStyle(SheetButtonStyle())
                Button("加入") { model.confirmPassword() }
                    .buttonStyle(SheetButtonStyle(emphasized: true))
                    .disabled(model.password.isEmpty)
            }
            .padding(.top, 12)
        }
        .padding(16)
        .frame(width: 250)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color(red: 0.145, green: 0.145, blue: 0.15))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Color.white.opacity(0.1), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.5), radius: 20, y: 8)
        .onAppear { focused = true }
    }
}

// MARK: - 小部件

private struct WiFiToggle: View {
    let isOn: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack(alignment: .leading) {
                Capsule(style: .continuous)
                    .fill(isOn ? AnyShapeStyle(ZTheme.accent) : AnyShapeStyle(Color.white.opacity(0.18)))
                    .frame(width: 46, height: 26)
                Circle()
                    .fill(Color.white)
                    .shadow(color: .black.opacity(0.2), radius: 1.4, y: 0.6)
                    .frame(width: 21, height: 21)
                    .offset(x: isOn ? 22.5 : 2.5)
            }
            .frame(width: 46, height: 26, alignment: .leading)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .animation(.spring(response: 0.24, dampingFraction: 0.82), value: isOn)
        .accessibilityElement()
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel("无线局域网")
        .accessibilityValue(isOn ? "开" : "关")
    }
}

private struct ScanningDot: View {
    @State private var spinning = false

    var body: some View {
        Circle()
            .trim(from: 0.12, to: 1)
            .stroke(Color.white.opacity(0.7), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
            .frame(width: 11, height: 11)
            .rotationEffect(.degrees(spinning ? 360 : 0))
            .animation(.linear(duration: 0.9).repeatForever(autoreverses: false), value: spinning)
            .onAppear { spinning = true }
    }
}

private struct SignalBars: View {
    let active: Int

    var body: some View {
        HStack(alignment: .bottom, spacing: 1.6) {
            ForEach(0..<4, id: \.self) { index in
                Capsule()
                    .fill(Color.white.opacity(index < active ? 0.85 : 0.22))
                    .frame(width: 2.5, height: 4 + CGFloat(index) * 2.6)
            }
        }
        .frame(height: 13, alignment: .bottom)
        .accessibilityHidden(true)
    }
}

private struct SheetButtonStyle: ButtonStyle {
    var emphasized = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 11.5, weight: emphasized ? .semibold : .regular))
            .foregroundStyle(emphasized ? Color.white : ZTheme.primaryText)
            .padding(.horizontal, 12)
            .frame(height: 24)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(
                        emphasized ? ZTheme.accent : Color.white.opacity(configuration.isPressed ? 0.2 : 0.12)
                    )
            )
    }
}

/// 菜单行：悬停高亮（和系统菜单一样，高亮块内缩、圆角 7）。
private struct MenuRowButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        RowBody(configuration: configuration)
    }

    private struct RowBody: View {
        let configuration: ButtonStyleConfiguration
        @State private var hovering = false

        var body: some View {
            configuration.label
                .padding(.horizontal, 6)
                .background(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(fill)
                        .padding(.horizontal, 6)
                )
                .contentShape(Rectangle())
                .onHover { value in
                    withAnimation(.easeOut(duration: 0.1)) { hovering = value }
                }
        }

        private var fill: Color {
            if configuration.isPressed { return Color.white.opacity(0.14) }
            return hovering ? Color.white.opacity(0.08) : .clear
        }
    }
}

enum WiFiPopupTheme {
    static let width: CGFloat = 304
    static let radius: CGFloat = 16
    static let shadowInset: CGFloat = 18
}
