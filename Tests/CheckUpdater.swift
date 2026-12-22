import AppKit
import Sparkle

// Run in a disposable copy of the packaged app so Sparkle validates the real bundle.
@main
@MainActor
struct CheckUpdater {
    static func main() {
        NSApplication.shared.setActivationPolicy(.prohibited)
        let controller = SPUStandardUpdaterController(startingUpdater: false, updaterDelegate: nil, userDriverDelegate: nil)
        do {
            try controller.updater.start()
        } catch {
            print("Sparkle failed to start", error)
            exit(1)
        }
        precondition(controller.updater.canCheckForUpdates)
        print("PASS Sparkle starts in the packaged app")
    }
}
