import Foundation
import ServiceManagement
import ZzBarCore

/// 登录项管理。macOS 13+ 统一走 SMAppService，不需要 LaunchAgent plist。
enum LaunchAtLogin {

    static var isEnabled: Bool {
        SMAppService.mainApp.status == .enabled
    }

    static var statusDescription: String {
        switch SMAppService.mainApp.status {
        case .enabled: return "已开启"
        case .notRegistered: return "未开启"
        case .requiresApproval: return "需在系统设置中批准"
        case .notFound: return "未找到应用"
        @unknown default: return "未知"
        }
    }

    @discardableResult
    static func set(_ enabled: Bool) -> Result<Void, Error> {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            return .success(())
        } catch {
            ZzLog.app.error("登录项设置失败: \(error.localizedDescription, privacy: .public)")
            return .failure(error)
        }
    }
}
