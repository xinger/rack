import AppKit
import ServiceManagement

struct Autorun {
    var status = { SMAppService.mainApp.status }
    var register = { try SMAppService.mainApp.register() }
    var unregister = { try SMAppService.mainApp.unregister() }
    var openSettings = { SMAppService.openSystemSettingsLoginItems() }

    var enabled: Bool { status() == .enabled }

    func setEnabled(_ value: Bool) {
        let current = status()
        guard value != (current == .enabled) else { return }
        do {
            if !value {
                try unregister()
            } else if current == .requiresApproval {
                openSettings()
            } else {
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
