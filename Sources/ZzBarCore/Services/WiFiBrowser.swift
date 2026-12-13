import CoreWLAN
import Foundation

/// 扫描到的一个 Wi-Fi 网络。只保留菜单里要显示的信息，`CWNetwork` 不往外泄。
public struct WiFiNetworkInfo: Identifiable, Equatable, Sendable {
    public let ssid: String
    public let rssi: Int
    public let isOpen: Bool
    /// 系统标记的"个人热点"（iPhone / iPad 的热点广播），菜单里单独分组。
    public let isPersonalHotspot: Bool
    /// 5 GHz / 6 GHz 的短标签，和系统菜单一样贴在信号条左边。
    public let bandLabel: String?

    public var id: String { ssid }

    public init(
        ssid: String,
        rssi: Int,
        isOpen: Bool,
        isPersonalHotspot: Bool = false,
        bandLabel: String? = nil
    ) {
        self.ssid = ssid
        self.rssi = rssi
        self.isOpen = isOpen
        self.isPersonalHotspot = isPersonalHotspot
        self.bandLabel = bandLabel
    }

    /// 四格信号，阈值按 macOS 菜单的习惯取。
    public var signalBars: Int {
        switch rssi {
        case (-58)...: return 4
        case (-68)...: return 3
        case (-78)...: return 2
        default: return 1
        }
    }

    /// 按信号强度去重、排序：同一个 SSID 有多台 AP 时只留最强的那台。
    public static func consolidate(_ networks: [WiFiNetworkInfo]) -> [WiFiNetworkInfo] {
        var best: [String: WiFiNetworkInfo] = [:]
        for network in networks {
            if let existing = best[network.ssid], existing.rssi >= network.rssi { continue }
            best[network.ssid] = network
        }
        return best.values.sorted {
            if $0.rssi != $1.rssi { return $0.rssi > $1.rssi }
            return $0.ssid.localizedStandardCompare($1.ssid) == .orderedAscending
        }
    }
}

/// 菜单里那颗 Wi-Fi 弹窗的数据来源：主动扫描、连接、断开、开关。
///
/// 与 `WiFiMonitor` 的分工：`WiFiMonitor` 只跟踪当前链路、常驻运行；
/// 这里只在用户打开弹窗时扫描，用完即停，避免常驻射频扫描的耗电。
public final class WiFiBrowser: @unchecked Sendable {

    public enum BrowserError: LocalizedError {
        case interfaceUnavailable
        case networkNotFound(String)
        case associationFailed(String)

        public var errorDescription: String? {
            switch self {
            case .interfaceUnavailable:
                return "Wi-Fi 接口不可用"
            case .networkNotFound(let ssid):
                return "找不到网络 \(ssid)"
            case .associationFailed(let message):
                return message
            }
        }
    }

    private let client = CWWiFiClient.shared()
    /// 扫描结果的 `CWNetwork` 缓存，连接时要用它，不再扫一次。
    /// 扫描在后台队列跑、连接也在后台队列跑，用锁把这块可变状态圈起来。
    private var scanned: [String: CWNetwork] = [:]
    private let lock = NSLock()

    public init() {}

    public var isAvailable: Bool { client.interface() != nil }

    public func isPowerOn() -> Bool {
        client.interface()?.powerOn() ?? false
    }

    public func currentSSID() -> String? {
        client.interface()?.ssid()
    }

    /// 系统里记住的"个人热点"名字（iPhone / iPad 的热点）。扫描到的同名网络
    /// 即使私有标记没给，也归到个人热点分组。
    public func hotspotSSIDs() -> Set<String> {
        guard let profiles = client.interface()?.configuration()?.networkProfiles else { return [] }
        var result: Set<String> = []
        for case let profile as CWNetworkProfile in profiles {
            let object = profile as NSObject
            guard object.responds(to: NSSelectorFromString("isPersonalHotspot")),
                (object.value(forKey: "isPersonalHotspot") as? Bool) == true,
                let ssid = profile.ssid
            else { continue }
            result.insert(ssid)
        }
        return result
    }

    /// 系统里记住过的网络（"已知网络"分组的依据）。
    public func knownSSIDs() -> Set<String> {
        guard let profiles = client.interface()?.configuration()?.networkProfiles else { return [] }
        var result: Set<String> = []
        for case let profile as CWNetworkProfile in profiles {
            if let ssid = profile.ssid { result.insert(ssid) }
        }
        return result
    }

    /// 同步阻塞扫描（约 1–3 s），调用方负责放到后台队列。
    public func scan() -> [WiFiNetworkInfo] {
        guard let interface = client.interface(), interface.powerOn() else {
            lock.lock()
            scanned = [:]
            lock.unlock()
            return []
        }
        do {
            let networks = try interface.scanForNetworks(withSSID: nil)
            let hotspotNames = hotspotSSIDs()
            var cache: [String: CWNetwork] = [:]
            var result: [WiFiNetworkInfo] = []
            for network in networks {
                guard let ssid = network.ssid, !ssid.isEmpty else { continue }
                let info = WiFiNetworkInfo(
                    ssid: ssid,
                    rssi: network.rssiValue,
                    isOpen: network.supportsSecurity(.none),
                    isPersonalHotspot: hotspotNames.contains(ssid) || Self.isPersonalHotspot(network),
                    bandLabel: Self.bandLabel(network)
                )
                if let existing = cache[ssid], existing.rssiValue >= network.rssiValue { continue }
                cache[ssid] = network
                result.append(info)
            }
            lock.lock()
            scanned = cache
            lock.unlock()
            return WiFiNetworkInfo.consolidate(result)
        } catch {
            ZzLog.wifi.error("扫描失败: \(error.localizedDescription, privacy: .public)")
            lock.lock()
            scanned = [:]
            lock.unlock()
            return []
        }
    }

    /// 系统没在公开头文件里给这个标记，但对象上一直有；拿不到就当不是热点。
    private static func isPersonalHotspot(_ network: CWNetwork) -> Bool {
        let object = network as NSObject
        guard object.responds(to: NSSelectorFromString("isPersonalHotspot")) else { return false }
        return (object.value(forKey: "isPersonalHotspot") as? Bool) ?? false
    }

    private static func bandLabel(_ network: CWNetwork) -> String? {
        switch network.wlanChannel?.channelBand {
        case .band5GHz: return "5G"
        case .band6GHz: return "6G"
        default: return nil
        }
    }

    @discardableResult
    public func setPower(_ on: Bool) -> Bool {
        guard let interface = client.interface() else { return false }
        do {
            try interface.setPower(on)
            if !on {
                lock.lock()
                scanned = [:]
                lock.unlock()
            }
            return true
        } catch {
            ZzLog.wifi.error("切换 Wi-Fi 失败: \(error.localizedDescription, privacy: .public)")
            return false
        }
    }

    /// 连接指定 SSID。密码只在需要时传；开放网络传 nil。
    public func join(ssid: String, password: String?) throws {
        guard let interface = client.interface() else { throw BrowserError.interfaceUnavailable }
        lock.lock()
        let cached = scanned[ssid]
        lock.unlock()
        guard let network = cached ?? rescanFor(ssid: ssid) else {
            throw BrowserError.networkNotFound(ssid)
        }
        do {
            try interface.associate(to: network, password: password)
        } catch {
            throw BrowserError.associationFailed(error.localizedDescription)
        }
    }

    public func disconnect() {
        client.interface()?.disassociate()
    }

    private func rescanFor(ssid: String) -> CWNetwork? {
        guard let interface = client.interface() else { return nil }
        let networks = try? interface.scanForNetworks(withSSID: nil)
        return networks?.first { $0.ssid == ssid }
    }
}
