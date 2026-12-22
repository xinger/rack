import AppKit

extension Rack {
    func addProject() {
        NSApp.activate(ignoringOtherApps: true)
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = "Choose Project"
        guard panel.runModal() == .OK, let url = panel.url?.resolvingSymlinksInPath() else { return }
        edit(projects.first { $0.path == url.path } ??
             Project(name: url.lastPathComponent, path: url.path, command: Project.suggestedCommand(url.path)))
    }

    func edit(_ p: Project) {
        NSApp.activate(ignoringOtherApps: true)
        let index = projects.firstIndex { $0.id == p.id }
        let alert = NSAlert()
        alert.messageText = index == nil ? "New Project" : "Edit Project"
        alert.informativeText = (p.path as NSString).abbreviatingWithTildeInPath
        let form = NSView(frame: NSRect(x: 0, y: 0, width: 374, height: 135))
        let name = NSTextField(string: p.name)
        let command = NSTextField(string: p.command)
        for (field, caption, y) in [(name, "Name", 88), (command, "Command", 31)] {
            let label = NSTextField(labelWithString: caption)
            label.frame = NSRect(x: 0, y: y + 27, width: 370, height: 18)
            field.frame = NSRect(x: 0, y: y, width: 374, height: 24)
            field.usesSingleLineMode = true
            field.cell?.isScrollable = true
            field.setAccessibilityLabel(caption)
            form.addSubview(label)
            form.addSubview(field)
        }
        command.font = .monospacedSystemFont(ofSize: 13, weight: .regular)
        let hint = NSTextField(labelWithString: "Git worktrees use the same command.")
        hint.textColor = .secondaryLabelColor
        hint.font = .systemFont(ofSize: 12)
        hint.frame = NSRect(x: 0, y: 3, width: 374, height: 19)
        form.addSubview(hint)
        alert.accessoryView = form
        alert.addButton(withTitle: index == nil ? "Add" : "Save")
        alert.addButton(withTitle: "Cancel").keyEquivalent = "\u{1b}"
        alert.window.initialFirstResponder = command
        name.nextKeyView = command
        while alert.runModal() == .alertFirstButtonReturn {
            var project = p
            project.name = name.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
            project.command = command.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !project.name.isEmpty, !project.command.isEmpty else {
                hint.stringValue = "Enter a name and a command."
                hint.textColor = .systemRed
                continue
            }
            var updated = projects
            if let index { updated[index] = project } else { updated.append(project) }
            save(updated)
            return
        }
    }

    func removeProject(_ p: Project) {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = "Remove “\(p.name)” from the menu?"
        alert.informativeText = "The project folder and its files will stay on your Mac."
        alert.addButton(withTitle: "Remove")
        alert.addButton(withTitle: "Cancel").keyEquivalent = "\u{1b}"
        if alert.runModal() == .alertFirstButtonReturn {
            save(projects.filter { $0.id != p.id })
        }
    }

    func showOutput(_ tree: Tree) {
        guard let job = jobs[tree.path] else { return }
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = tree.name
        alert.informativeText = "\(tree.path)\n$ \(job.command)"
        let scroll = NSTextView.scrollableTextView()
        scroll.frame = NSRect(x: 0, y: 0, width: 520, height: 290)
        scroll.borderType = .bezelBorder
        guard let text = scroll.documentView as? NSTextView else { return }
        text.font = .monospacedSystemFont(ofSize: 12, weight: .regular)
        text.isEditable = false
        text.textContainerInset = NSSize(width: 6, height: 6)
        alert.accessoryView = scroll
        alert.addButton(withTitle: "Close")
        alert.addButton(withTitle: "Refresh")
        repeat {
            text.string = job.output.replacingOccurrences(of: "\u{1b}\\[[0-9;?]*[a-zA-Z]", with: "", options: .regularExpression)
            text.scrollToEndOfDocument(nil)
        } while alert.runModal() == .alertSecondButtonReturn
    }
}
