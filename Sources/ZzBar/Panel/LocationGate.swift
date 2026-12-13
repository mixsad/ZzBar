import CoreLocation
import Foundation

/// Wi-Fi 扫描的 SSID 名称受"定位服务"管辖：没有定位授权时 CoreWLAN 只给 BSSID 和信号，
/// 名字一律为空，扫出来等于没用。这里负责在第一次打开 Wi-Fi 菜单时申请一次授权。
@MainActor
final class LocationGate: NSObject, CLLocationManagerDelegate {

    static let shared = LocationGate()

    private let manager = CLLocationManager()
    private var requestedThisLaunch = false

    /// 授权状态变化（包含首次授权、用户在系统设置里改完回来）。
    var onChange: ((CLAuthorizationStatus) -> Void)?

    override init() {
        super.init()
        manager.delegate = self
    }

    var status: CLAuthorizationStatus { manager.authorizationStatus }

    var isAuthorized: Bool {
        status == .authorized || status == .authorizedAlways
    }

    /// 只在"尚未决定"时弹一次系统授权框，用户拒绝后不再骚扰。
    func requestIfNeeded() {
        guard status == .notDetermined, !requestedThisLaunch else { return }
        requestedThisLaunch = true
        manager.requestWhenInUseAuthorization()
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor in
            self.onChange?(status)
        }
    }
}
