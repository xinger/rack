import AppKit
import Sparkle
private func statusColor(_ job: Job?) -> NSColor {
    guard let job else { return .systemGray }
    if job.stopping { return .systemOrange }
    if job.active { return .systemGreen }
    return job.failed ? .systemRed : .systemGray
}

extension Rack: NSMenuDelegate {
    func related(_ p: Project) -> [Tree] {
        var list = trees[p.id] ?? []
        for (path, id) in owners where id == p.id && path != p.path && jobs[path]?.active == true {
            if !list.contains(where: { $0.path == path }) {
                list.append(Tree(name: (path as NSString).lastPathComponent, path: path))
            }
        }
        return list
    }

    func rebuild(modifiers: NSEvent.ModifierFlags) {
        let extended = modifiers.contains(.option)
        menu.removeAllItems()
        menu.autoenablesItems = false
        if projects.isEmpty && !extended {
            let hint = NSMenuItem(title: "Option-click to add a project", action: nil, keyEquivalent: "")
            hint.isEnabled = false
            menu.addItem(hint)
        }
        for project in projects {
            let trees = related(project)
            let root = Tree(name: project.name, path: project.path)
            let row = serverItem(menu, project, root, title: project.name, extended: extended)
            if extended || !trees.isEmpty {
                let sub = NSMenu(title: project.name)
                sub.autoenablesItems = false
                populate(sub, project, root, trees, extended: extended)
                row.view = nil
                row.submenu = sub
            }
        }
        guard extended else { return }
        if !projects.isEmpty { menu.addItem(.separator()) }
        if jobs.values.contains(where: \.active) {
            command(menu, "Stop All", "stop.circle") { [weak self] in
                self?.jobs.values.forEach { $0.stop() }
            }
        }
        command(menu, "Add Project…", "plus") { [weak self] in self?.addProject() }
        menu.addItem(.separator())
        addAutorunMenu()
        let update = command(menu, "Check for Updates…", "arrow.triangle.2.circlepath") { [weak self] in
            self?.updater?.checkForUpdates(nil)
        }
        update.isEnabled = updater?.updater.canCheckForUpdates == true
        command(menu, "Quit rack", "power") { NSApp.terminate(nil) }
    }

    private func populate(_ sub: NSMenu, _ p: Project, _ root: Tree, _ list: [Tree], extended: Bool) {
        let action = jobs[p.path]?.active == true ? "Stop" : "Run"
        let folder = (root.path as NSString).lastPathComponent
        serverItem(sub, p, root, title: extended ? action : folder, extended: extended)
        if !list.isEmpty {
            sub.addItem(.separator())
            if extended { sub.addItem(.sectionHeader(title: "Git Worktrees")) }
        }
        for tree in list {
            serverItem(sub, p, tree, title: tree.name, extended: extended)
        }
        guard extended else { return }
        let logs = ([root] + list).filter { jobs[$0.path] != nil }
        sub.addItem(.separator())
        if !logs.isEmpty {
            let output = NSMenuItem(title: "Command Output", action: nil, keyEquivalent: "")
            output.image = NSImage(systemSymbolName: "text.alignleft", accessibilityDescription: nil)
            let options = NSMenu(title: output.title)
            options.autoenablesItems = false
            for tree in logs {
                command(options, tree.name, "terminal") { [weak self] in self?.showOutput(tree) }
            }
            output.submenu = options
            sub.addItem(output)
        }
        command(sub, "Show in Finder", "folder") {
            NSWorkspace.shared.open(URL(fileURLWithPath: p.path, isDirectory: true))
        }
        command(sub, "Edit…", "pencil") { [weak self] in self?.edit(p) }
        let remove = command(sub, "Remove from Menu…", "minus.circle") { [weak self] in self?.removeProject(p) }
        remove.isEnabled = !([root] + list).contains { jobs[$0.path]?.active == true }
    }

    @discardableResult
    private func serverItem(_ menu: NSMenu, _ p: Project, _ tree: Tree, title: String, extended: Bool) -> NSMenuItem {
        let row = command(menu, title) { [weak self] in self?.toggle(p, tree.path) }
        row.identifier = NSUserInterfaceItemIdentifier(tree.path)
        if extended { row.toolTip = "\(tree.path)\n\(p.command)" }
        updateIndicator(row, path: tree.path)
        return row
    }

    @discardableResult
    private func command(_ menu: NSMenu, _ title: String, _ icon: String? = nil,
                         run: @escaping () -> Void) -> NSMenuItem {
        let row = NSMenuItem(title: title, action: #selector(performCommand(_:)), keyEquivalent: "")
        row.target = self
        row.representedObject = run
        if let icon { row.image = NSImage(systemSymbolName: icon, accessibilityDescription: nil) }
        menu.addItem(row)
        return row
    }

    @objc private func performCommand(_ item: NSMenuItem) {
        (item.representedObject as? () -> Void)?()
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        guard menu === self.menu, !trackingMenu else { return }
        let flags = NSApp.currentEvent?.modifierFlags ?? NSEvent.modifierFlags
        rebuild(modifiers: flags)
        scan()
    }

    func menuWillOpen(_ menu: NSMenu) { trackingMenu = true }
    func menuDidClose(_ menu: NSMenu) { trackingMenu = false }

    func refreshIndicators(_ menu: NSMenu) {
        for item in menu.items {
            if let path = item.identifier?.rawValue, path.hasPrefix("/") { updateIndicator(item, path: path) }
            if let sub = item.submenu { refreshIndicators(sub) }
        }
    }

    private func updateIndicator(_ item: NSMenuItem, path: String) {
        let job = jobs[path]
        let color = statusColor(job)
        item.isEnabled = job?.stopping != true
        item.image = NSImage(size: NSSize(width: 16, height: 16), flipped: false) { _ in
            color.setFill()
            NSBezierPath(ovalIn: NSRect(x: 4, y: 4, width: 8, height: 8)).fill()
            return true
        }
        if #available(macOS 27.0, *) { item.preferredImageVisibility = .visible }
        guard !item.hasSubmenu, let job, let url = job.serverURL else {
            item.view = nil
            if !item.hasSubmenu, let job, !job.active, job.failed || !job.output.isEmpty {
                attachOutput(item, Tree(name: item.title, path: path))
            }
            return
        }
        item.view = RunningRow(item: item, url: url) { [weak self, weak job] in
            guard let self, let job, self.jobs[path] === job, let address = job.serverURL else { return }
            self.openURL(address)
        }
    }

    private func attachOutput(_ item: NSMenuItem, _ tree: Tree) {
        let sub = NSMenu(title: tree.name)
        sub.autoenablesItems = false
        command(sub, "View Logs", "text.alignleft") { [weak self] in self?.showOutput(tree) }
        command(sub, "Run in Terminal", "terminal") { [weak self] in
            guard let self, let job = self.jobs[tree.path], !job.active else { return }
            self.runTerminal(job.path, job.command)
        }
        item.submenu = sub
    }

    private func addAutorunMenu() {
        let item = menu.addItem(withTitle: "Autorun", action: nil, keyEquivalent: "")
        let options = NSMenu(title: item.title)
        options.autoenablesItems = false
        let enabled = autorun.enabled
        for (title, value) in [("On", true), ("Off", false)] {
            let choice = command(options, title) { [weak self] in self?.autorun.setEnabled(value) }
            choice.state = enabled == value ? .on : .off
        }
        item.submenu = options
    }
}
