import AppKit
import Sparkle

#if !CHECK
@main
enum Launcher {
    static func main() {
        let app = NSApplication.shared
        let delegate = Rack()
        app.setActivationPolicy(.accessory)
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }
}
#endif

final class Rack: NSObject, NSApplicationDelegate {
    let menu = NSMenu(title: "rack")
    var projects: [Project] = []
    var trees: [UUID: [Tree]] = [:]
    var jobs: [String: Job] = [:]
    var owners: [String: UUID] = [:]
    private var item: NSStatusItem?
    private var quitting = false
    private var scanning = Set<UUID>()
    private var loadError: Error?
    private let gitQueue = DispatchQueue(label: "rack.git", qos: .userInitiated)

    var trackingMenu = false
    var openURL: (URL) -> Void = { url in
        if !NSWorkspace.shared.open(url) { NSSound.beep() }
    }

    var runTerminal: (String, String) -> Void = TerminalCommand.open
    private var resumeBranches: [UUID: Set<String>] = [:]

    let indicator = RackIndicator()
    var updater: SPUStandardUpdaterController?
    var autorun = Autorun()

    func applicationDidFinishLaunching(_ notification: Notification) {
        let status = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item = status
        if let button = status.button { indicator.install(on: button) }
        menu.delegate = self
        status.menu = menu
        do { projects = try Project.load() } catch { loadError = error }
        updateStatus()
        installEditingShortcuts()
        updater = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: nil, userDriverDelegate: nil)
        if let ids = ProcessInfo.processInfo.environment["RACK_RESUME_PROJECTS"] {
            unsetenv("RACK_RESUME_PROJECTS")
            resumeProjects(ids)
        }
        scan()
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        let live = jobs.values.filter(\.active)
        guard !live.isEmpty else { return .terminateNow }
        guard !quitting else { return .terminateLater }
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = "Stop servers and quit?"
        alert.informativeText = "rack will stop all servers it started. Other processes will keep running."
        alert.addButton(withTitle: "Stop and Quit")
        alert.addButton(withTitle: "Cancel").keyEquivalent = "\u{1b}"
        guard alert.runModal() == .alertFirstButtonReturn else { return .terminateCancel }
        quitting = true
        DispatchQueue.main.async {
            live.forEach { $0.stop() }
            self.checkExit()
        }
        return .terminateLater
    }

    func toggle(_ p: Project, _ path: String) {
        guard !quitting else { return }
        if let job = jobs[path], job.active { job.stop(); return }
        let job = Job(path: path, command: p.command)
        jobs[path] = job
        owners[path] = p.id
        job.changed = { [weak self] in self?.updateStatus() }
        job.start()
    }

    func updateStatus() {
        updateIndicatorState()
        if trackingMenu { refreshIndicators(menu) }
    }

    func scan() {
        for p in projects where scanning.insert(p.id).inserted {
            gitQueue.async {
                let result = Git.others(p.path)
                DispatchQueue.main.async {
                    self.scanning.remove(p.id)
                    if self.projects.contains(where: { $0.id == p.id && $0.path == p.path }) {
                        self.trees[p.id] = result
                        self.updateIndicatorState()
                        if let branches = self.resumeBranches.removeValue(forKey: p.id) {
                            self.resumeWorktrees(p, branches, deadline: .now() + 5)
                        }
                    }
                }
            }
        }
    }

    func save(_ updated: [Project]) {
        do {
            if let error = loadError { throw error }
            try Project.save(updated)
            projects = updated
            updateIndicatorState()
            scan()
        } catch {
            NSAlert(error: error).runModal()
        }
    }

    private func checkExit() {
        if jobs.values.contains(where: \.active) {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { self.checkExit() }
        } else {
            NSApp.reply(toApplicationShouldTerminate: true)
        }
    }

    private func installEditingShortcuts() {
        let main = NSMenu()
        let edit = NSMenu(title: "Edit")
        main.addItem(withTitle: "Edit", action: nil, keyEquivalent: "").submenu = edit
        for (title, action, key) in [("Cut", "cut:", "x"), ("Copy", "copy:", "c"),
                                      ("Paste", "paste:", "v"), ("Select All", "selectAll:", "a"),
                                      ("Undo", "undo:", "z")] {
            edit.addItem(withTitle: title, action: NSSelectorFromString(action), keyEquivalent: key)
        }
        NSApp.mainMenu = main
    }

    func resumeProjects(_ ids: String) {
        // UUID selects a project root. UUID:branch selects only a worktree returned by Git.
        for entry in ids.split(separator: ",") {
            let parts = entry.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
            guard let id = UUID(uuidString: String(parts[0])),
                  let project = projects.first(where: { $0.id == id }) else { continue }
            if parts.count == 2 {
                resumeBranches[id, default: []].insert(String(parts[1]))
            } else if jobs[project.path] == nil {
                toggle(project, project.path)
            }
        }
    }

    private func resumeWorktrees(_ project: Project, _ branches: Set<String>, deadline: DispatchTime) {
        guard !quitting, projects.contains(project) else { return }
        // Give the primary server first choice of port, even if a worktree starts faster.
        if let root = jobs[project.path], root.active, root.serverURL == nil, DispatchTime.now() < deadline {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
                self?.resumeWorktrees(project, branches, deadline: deadline)
            }
            return
        }
        for tree in trees[project.id] ?? [] where branches.contains(tree.name) && jobs[tree.path] == nil {
            toggle(project, tree.path)
        }
    }

    private func updateIndicatorState() {
        let running = jobs.values.contains { $0.active && !$0.stopping }
        let failed = jobs.contains { path, job in
            guard job.failed, !job.active else { return false }
            return projects.contains { project in
                project.path == path || trees[project.id]?.contains { $0.path == path } == true
            }
        }
        indicator.state = failed ? (running ? .mixed : .failed) : (running ? .running : .idle)
        item?.button?.setAccessibilityLabel("rack · " + indicator.state.rawValue)
    }
}
