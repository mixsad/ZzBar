import Combine
import Foundation
import ZzBarCore

/// Wi-Fi 弹窗的状态。扫描在后台队列跑，结果回到主线程，UI 只读这里。
@MainActor
final class WiFiPopupModel: ObservableObject {

    enum Page: Equatable {
        case main
        case other
    }

    struct PasswordPrompt: Equatable {
        var ssid: String
    }

    @Published private(set) var isOn: Bool
    @Published private(set) var networks: [WiFiNetworkInfo] = []
    @Published private(set) var known: Set<String> = []
    @Published private(set) var isScanning = false
    @Published private(set) var busySSID: String?
    @Published private(set) var connectedSSID: String?
    @Published private(set) var errorText: String?
    /// SSID 名称需要定位授权；没授权时菜单里只给一条提示 + 跳转按钮。
    @Published private(set) var needsLocationAccess = false

    @Published var page: Page = .main
    @Published var prompt: PasswordPrompt?
    @Published var password = ""

    /// 连接成功 / Wi-Fi 开关后通知外壳刷新主面板和状态栏。
    var onStateChanged: (() -> Void)?

    private let browser = WiFiBrowser()
    private var scanToken = 0

    init() {
        isOn = browser.isPowerOn()
        connectedSSID = browser.currentSSID()
        needsLocationAccess = !LocationGate.shared.isAuthorized
        LocationGate.shared.onChange = { [weak self] _ in
            self?.refresh()
        }
    }

    var hotspotNetworks: [WiFiNetworkInfo] {
        networks.filter(\.isPersonalHotspot)
    }

    var knownNetworks: [WiFiNetworkInfo] {
        networks.filter { !$0.isPersonalHotspot && known.contains($0.ssid) }
    }

    var otherNetworks: [WiFiNetworkInfo] {
        networks.filter { !$0.isPersonalHotspot && !known.contains($0.ssid) }
    }

    // MARK: - 扫描

    /// 每次打开弹窗回到首页并清掉上一次的错误。
    func prepareForPresentation() {
        page = .main
        errorText = nil
        prompt = nil
        password = ""
        isOn = browser.isPowerOn()
        connectedSSID = browser.currentSSID()
        needsLocationAccess = !LocationGate.shared.isAuthorized
        LocationGate.shared.requestIfNeeded()
    }

    func refresh() {
        errorText = nil
        isScanning = true
        needsLocationAccess = !LocationGate.shared.isAuthorized
        scanToken += 1
        let token = scanToken
        let browser = self.browser

        DispatchQueue.global(qos: .userInitiated).async { [weak self, browser] in
            let known = browser.knownSSIDs()
            let found = browser.scan()
            Task { @MainActor in
                guard let self, token == self.scanToken else { return }
                // 扫描期间用户可能把 Wi-Fi 关了，这时别把旧结果写回去。
                self.known = self.isOn ? known : []
                self.networks = self.isOn ? found : []
                self.isScanning = false
                self.connectedSSID = browser.currentSSID()
                if ProcessInfo.processInfo.environment["ZZBAR_DEBUG_WIFI_DEMO"] == "1" {
                    // 只用于截图/演示：不依赖真实扫描与定位授权。
                    self.known = ["家里 Wi-Fi"]
                    self.networks = [
                        WiFiNetworkInfo(
                            ssid: "Air", rssi: -52, isOpen: false, isPersonalHotspot: true,
                            bandLabel: "5G"),
                        WiFiNetworkInfo(ssid: "家里 Wi-Fi", rssi: -46, isOpen: false),
                        WiFiNetworkInfo(ssid: "Coffee Shop", rssi: -71, isOpen: true),
                        WiFiNetworkInfo(ssid: "会议室", rssi: -80, isOpen: false),
                    ]
                    self.connectedSSID = "家里 Wi-Fi"
                    self.needsLocationAccess = false
                }
            }
        }
    }

    // MARK: - 开关

    func setPower(_ on: Bool) {
        isOn = on
        errorText = nil
        if !browser.setPower(on) {
            isOn = !on
            errorText = "无线局域网切换失败"
            return
        }
        if on {
            refresh()
        } else {
            networks = []
            known = []
            connectedSSID = nil
            page = .main
        }
        onStateChanged?()
    }

    // MARK: - 连接

    func select(_ network: WiFiNetworkInfo) {
        guard isOn else { return }
        errorText = nil

        if network.ssid == connectedSSID {
            busySSID = network.ssid
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.browser.disconnect()
                self.busySSID = nil
                self.connectedSSID = nil
                self.onStateChanged?()
                self.refresh()
            }
            return
        }

        if network.isOpen {
            join(ssid: network.ssid, password: nil, promptOnFailure: false)
        } else if known.contains(network.ssid) {
            // 已知网络先让系统用钥匙串里的密码试一次，失败再问用户要。
            join(ssid: network.ssid, password: nil, promptOnFailure: true)
        } else {
            password = ""
            prompt = PasswordPrompt(ssid: network.ssid)
        }
    }

    func confirmPassword() {
        guard let prompt else { return }
        let secret = password
        self.prompt = nil
        password = ""
        join(ssid: prompt.ssid, password: secret, promptOnFailure: true)
    }

    func cancelPassword() {
        prompt = nil
        password = ""
    }

    private func join(ssid: String, password: String?, promptOnFailure: Bool) {
        busySSID = ssid
        errorText = nil
        let browser = self.browser

        DispatchQueue.global(qos: .userInitiated).async { [weak self, browser] in
            var failure: String?
            do {
                try browser.join(ssid: ssid, password: password)
            } catch {
                failure = error.localizedDescription
            }
            Task { @MainActor in
                guard let self else { return }
                self.busySSID = nil
                if let failure {
                    self.errorText = failure
                    if promptOnFailure {
                        self.password = ""
                        self.prompt = PasswordPrompt(ssid: ssid)
                    }
                } else {
                    self.connectedSSID = ssid
                    self.onStateChanged?()
                }
                self.refresh()
            }
        }
    }
}
