import Foundation
import ServiceManagement

@MainActor
final class LoginItemManager {
    private let readStatus: () -> SMAppService.Status
    private let register: () throws -> Void
    private let unregister: () throws -> Void
    private(set) var errorMessage: AppText?

    init(
        readStatus: @escaping () -> SMAppService.Status = { SMAppService.mainApp.status },
        register: @escaping () throws -> Void = { try SMAppService.mainApp.register() },
        unregister: @escaping () throws -> Void = { try SMAppService.mainApp.unregister() }
    ) {
        self.readStatus = readStatus
        self.register = register
        self.unregister = unregister
    }

    var status: SMAppService.Status { readStatus() }

    var isEnabled: Bool {
        status == .enabled
    }

    var isRegistered: Bool {
        status == .enabled || status == .requiresApproval
    }

    func openSettings() {
        SMAppService.openSystemSettingsLoginItems()
    }

    @discardableResult
    func setEnabled(_ enabled: Bool) -> Bool {
        do {
            if enabled {
                if !isRegistered {
                    try register()
                }
            } else if isRegistered {
                try unregister()
            }
            errorMessage = nil
            return true
        } catch {
            errorMessage = "無法更新登入啟動：\(error.localizedDescription)"
            NSLog("KeyTandem 無法更新登入啟動：%@", error.localizedDescription)
            return false
        }
    }
}
