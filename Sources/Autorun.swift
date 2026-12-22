import AppKit
import ServiceManagement

struct Autorun {
    var status = { SMAppService.mainApp.status }
    var register = { try SMAppService.mainApp.register() }
    var unregister = { try SMAppService.mainApp.unregister() }
    var openSettings = { SMAppService.openSystemSettingsLoginItems() }

    var enabled: Bool { status() == .enabled }

    func toggle() {
        do {
            switch status() {
            case .enabled:
                try unregister()
            case .requiresApproval:
                openSettings()
            default:
                try register()
                if status() == .requiresApproval { openSettings() }
            }
        } catch {
            if status() == .requiresApproval {
                openSettings()
                return
            }
            NSApp.activate(ignoringOtherApps: true)
            let alert = NSAlert(error: error)
            alert.messageText = "Couldn’t change Autorun"
            alert.informativeText = error.localizedDescription
            alert.runModal()
        }
    }
}
