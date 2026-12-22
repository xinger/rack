import Foundation
import Darwin
import AppKit
import ServiceManagement

@main
struct Check {
    static func main() throws {
        checkLinks()
        let fixture = CommandLine.arguments[1]
        let root = fixture + "/main repo/web"
        let other = fixture + "/other tree/web"
        let p = Project(name: "test", path: root, command: "npm run dev")
        let config = URL(fileURLWithPath: fixture + "/settings.json")
        precondition(tryLoad(config) == [])
        try Project.save([p], to: config)
        precondition(tryLoad(config) == [p])
        let trees = Git.others(root)
        precondition(trees.count == 1 && trees.first?.path == other && trees.first?.name == "feature/demo")
        precondition(Git.others(other).first?.path == root)
        precondition(Git.others(fixture).isEmpty)
        print("PASS settings, Git discovery, nested paths, linked worktree")
        let a = Job(path: root, command: p.command)
        let b = Job(path: other, command: p.command)
        a.start()
        b.start()
        guard wait({ pid(root) != nil && pid(other) != nil }) else {
            a.stop(); b.stop()
            print("FAIL starting servers", a.output, b.output)
            _ = wait { !a.active && !b.active }
            exit(1)
        }
        let _ = NSApplication.shared
        let preview = Rack()
        preview.projects = [p]
        preview.trees[p.id] = trees
        preview.jobs = [root: a, other: b]
        preview.updateStatus()
        let bothRunning = preview.indicator.state == .running
        let detected = wait { a.serverURL != nil && b.serverURL != nil }
        if detected { checkBrowserButtons(preview, p, other) }
        let first = pid(root)!, second = pid(other)!
        let separate = first != second && a.active && b.active
        a.stop()
        let stopped = wait { !a.active && kill(first, 0) != 0 }
        let independent = b.active && kill(second, 0) == 0
        preview.updateStatus()
        let onlyBranch = preview.indicator.state == .running
        let failed = Job(path: root, command: "exit 17")
        failed.start()
        preview.jobs[root] = failed
        let failedWithRunning = wait { failed.failed && !failed.active }
        preview.updateStatus()
        let mixed = preview.indicator.state == .mixed
        b.stop()
        let clean = wait { !b.active && kill(second, 0) != 0 }
        precondition(separate && stopped && independent && clean)
        precondition(bothRunning && onlyBranch && failedWithRunning && mixed)
        preview.updateStatus()
        precondition(preview.indicator.state == .failed)
        preview.jobs[root] = a
        preview.updateStatus()
        precondition(preview.indicator.state == .idle)
        preview.jobs[other] = Job(path: other, command: "exit 18")
        preview.jobs[other]?.start()
        precondition(wait { preview.jobs[other]?.failed == true })
        preview.jobs[root] = failed
        preview.updateStatus()
        precondition(preview.indicator.state == .failed)
        preview.projects = []
        preview.updateStatus()
        precondition(preview.indicator.state == .idle)
        precondition(preview.indicator.hitTest(.zero) == nil)
        precondition(preview.indicator.state.color == nil)
        precondition(RackIndicator.State.allCases.filter { $0.color != nil } == [.running, .mixed, .failed])
        print("PASS native idle icon and green, yellow and red indicators including worktrees")
        precondition(detected && a.serverURL == nil && b.serverURL == nil)
        precondition(a.output.contains("ready") && b.output.contains("ready"))
        print("PASS parallel npm servers and independent shutdown")
        let c = Job(path: root, command: "echo OOPS >&2; exit 17")
        c.start()
        precondition(wait { c.failed && c.output.contains("OOPS") && !c.active })
        print("PASS stderr and failed exit")
        checkAutorun()
        let app = Rack()
        app.rebuild(modifiers: [])
        precondition(app.menu.items.allSatisfy { !$0.isEnabled })
        let actions = ["Add Project…", "Autorun", "Check for Updates…", "Quit rack"]
        app.rebuild(modifiers: .option)
        precondition(titles(app.menu) == actions)
        app.projects = [p]
        app.jobs[root] = c
        app.rebuild(modifiers: [])
        precondition(app.menu.items.first?.submenu.map(titles) == ["View Logs", "Run in Terminal"])
        app.jobs.removeValue(forKey: root)
        app.rebuild(modifiers: .shift)
        precondition(titles(app.menu) == [p.name] && app.menu.items[0].submenu == nil)
        app.trees[p.id] = trees
        app.rebuild(modifiers: [])
        let row = app.menu.items[0]
        precondition(titles(app.menu) == [p.name] && row.view == nil && row.image != nil)
        precondition(titles(row.submenu!) == ["web", "feature/demo"])
        precondition(row.toolTip == nil && row.submenu!.items.allSatisfy { $0.toolTip == nil })
        row.submenu!.performActionForItem(at: 0)
        precondition(app.jobs[root]?.active == true)
        app.rebuild(modifiers: [.option, .shift])
        precondition(titles(app.menu) == [p.name, "Stop All"] + actions)
        let expanded = app.menu.items[0].submenu!
        let editIcon = expanded.item(withTitle: "Edit…")?.image
        app.refreshIndicators(app.menu)
        precondition(expanded.item(withTitle: "Edit…")?.image === editIcon)
        precondition(app.menu.items[0].toolTip == "\(root)\n\(p.command)")
        precondition(expanded.items.first?.toolTip == "\(root)\n\(p.command)")
        precondition(expanded.item(withTitle: "feature/demo")?.toolTip == "\(other)\n\(p.command)")
        precondition(titles(expanded) == ["Stop", "feature/demo", "Command Output", "Show in Finder", "Edit…", "Remove from Menu…"])
        precondition(expanded.items.last?.isEnabled == false)
        app.rebuild(modifiers: [])
        precondition(titles(app.menu) == [p.name])
        precondition(titles(app.menu.items[0].submenu!) == ["web", "feature/demo"])
        precondition(app.menu.items[0].toolTip == nil && app.menu.items[0].submenu!.items.allSatisfy { $0.toolTip == nil })
        app.menu.performActionForItem(at: 0)
        precondition(wait { app.jobs[root]?.active == false })
        app.jobs[root] = a
        app.rebuild(modifiers: [])
        precondition(titles(app.menu.items[0].submenu!) == ["web", "feature/demo"])
        app.rebuild(modifiers: .option)
        precondition(app.menu.items.first?.submenu?.items.first?.title == "Run")
        app.rebuild(modifiers: [])
        let branches = app.menu.items[0].submenu!
        branches.performActionForItem(at: branches.indexOfItem(withTitle: "feature/demo"))
        precondition(app.jobs[other]?.active == true)
        print("PASS native NSMenu, Option-only actions, Run/Stop and worktree")
        app.jobs[other]?.stop()
        precondition(wait { app.jobs[other]?.active == false })
        app.jobs[other] = b
        app.rebuild(modifiers: [])
        precondition(app.menu.items.first?.submenu?.item(withTitle: "feature/demo")?.submenu.map(titles) == ["View Logs", "Run in Terminal"])
        precondition(app.menu.items[0].submenu!.items.first?.submenu.map(titles) == ["View Logs", "Run in Terminal"])
        print("PASS failed and stopped server logs in regular menu")
        try checkDebugActions(app, p, other, fixture)
        let restored = Rack()
        var testProject = p
        testProject.command = "sleep 1"
        restored.projects = [testProject]
        restored.resumeProjects("\(p.id),\(p.id):feature/demo,\(p.id):missing")
        restored.scan()
        precondition(wait { restored.trees[p.id] != nil })
        precondition(restored.jobs[root]?.active != true || restored.jobs[other] == nil,
                     "Worktree must wait for the primary server to bind or exit")
        precondition(wait { restored.jobs.count == 2 && !restored.jobs.values.contains(where: \.active) })
        precondition(Set(restored.jobs.keys) == [root, other] && restored.owners[other] == p.id)
        print("PASS resume project and selected worktree")
    }
    static func tryLoad(_ url: URL) -> [Project]? { try? Project.load(from: url) }
    static func wait(_ condition: () -> Bool) -> Bool {
        let end = Date().addingTimeInterval(12)
        while !condition() && Date() < end { RunLoop.main.run(until: Date().addingTimeInterval(0.03)) }
        return condition()
    }
    static func pid(_ dir: String) -> Int32? {
        guard let line = try? String(contentsOfFile: dir + "/running", encoding: .utf8),
              let part = line.split(separator: " ").first else { return nil }
        return Int32(part)
    }
    static func titles(_ menu: NSMenu) -> [String] {
        menu.items.filter { !$0.isSeparatorItem && !$0.isSectionHeader }.map(\.title)
    }
    static func checkLinks() {
        var parser = LocalServerLinks()
        parser.consume(Data("Docs https://vite.dev/\nNetwork: http://192.168.1.1:8000/\nLocal: http://localhost.evil.test:5173/\nLocal: http://localhost:3000@evil.example/\n".utf8))
        precondition(parser.url == nil)
        parser.consume(Data("➜  Local:   \u{1B}[36mhttp://localhost:\u{1B}[1m51".utf8))
        precondition(parser.url == nil)
        parser.consume(Data("74\u{1B}[22m/app/\u{1B}[39m\r\nNetwork: http://192.168.1.1:5174/\n".utf8))
        precondition(parser.url?.absoluteString == "http://localhost:5174/app/")
        parser.consume(Data("proxy http://localhost:8080/\n".utf8))
        precondition(parser.url?.port == 5174)
        parser.consume(Data("Local: https://127.0.0.1:3001/\n".utf8))
        precondition(parser.url?.absoluteString == "https://127.0.0.1:3001/")
        parser.consume(Data("Local: http://0.0.0.0:4000/\n".utf8))
        precondition(parser.url?.absoluteString == "http://localhost:4000/")
        print("PASS local addresses, split ANSI output, host filtering and URL updates")
    }

    static func checkBrowserButtons(_ app: Rack, _ project: Project, _ branch: String) {
        var opened = [URL]()
        app.openURL = { opened.append($0) }
        app.rebuild(modifiers: [])
        precondition(app.menu.items[0].badge == nil, "No server count in the project menu")
        let menu = app.menu.items[0].submenu!
        guard let main = menu.items[0].view as? RunningRow,
              let worktree = menu.item(withTitle: "feature/demo")?.view as? RunningRow else {
            fatalError("Expected buttons for both servers")
        }
        precondition(opened.isEmpty && main.toolTip == nil)
        let hit = main.hitTest(NSPoint(x: 55, y: main.bounds.midY))
        precondition(hit === main, "Clicking the title must reach the server toggle")
        precondition(main.hitTest(NSPoint(x: main.openButton.frame.midX, y: main.bounds.midY)) === main.openButton)
        main.openButton.performClick(nil)
        worktree.openButton.performClick(nil)
        precondition(opened.count == 2 && opened[0] != opened[1])
        for (path, url) in zip([project.path, branch], opened) {
            let info = try! String(contentsOfFile: path + "/running", encoding: .utf8)
            precondition(url.port == Int(info.split(separator: " ").last!) && app.jobs[path]?.active == true)
        }
        app.trees[project.id] = []
        app.rebuild(modifiers: [])
        precondition(app.menu.items[0].view is RunningRow)
        print("PASS browser buttons for independent ports, no auto-open or stop")
    }
    static func checkDebugActions(_ app: Rack, _ p: Project, _ other: String, _ fixture: String) throws {
        let tree = Tree(name: "sequence", path: other)
        let failure = Job(path: other, command: "echo FAILED >&2; exit 17")
        app.jobs[other] = failure
        failure.changed = { [weak app] in app?.updateStatus() }
        failure.start()
        app.rebuild(modifiers: [])
        app.menuWillOpen(app.menu)
        let row = app.menu.items[0].submenu!.item(withTitle: "feature/demo")!
        precondition(wait { !failure.active && failure.failed })
        precondition(row.submenu.map(titles) == ["View Logs", "Run in Terminal"])
        var debug: (String, String)?
        app.runTerminal = { path, command in debug = (path, command) }
        row.submenu!.performActionForItem(at: 1)
        precondition(debug?.0 == tree.path && debug?.1 == failure.command)
        precondition(!failure.active && failure.output.contains("FAILED"))
        app.menuDidClose(app.menu)
        app.rebuild(modifiers: .option)
        precondition(app.menu.items[0].submenu!.item(withTitle: "feature/demo")!.submenu.map(titles) == ["View Logs", "Run in Terminal"])
        let dir = fixture + "/O'Brien $HOME (test)"
        try FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
        let cmd = #"printf '%s' "$PWD" > actual; echo "it's ok" > message; exit 19"#
        let script = try TerminalCommand.make(path: dir, command: cmd)
        let shell = Process()
        shell.executableURL = script
        shell.standardInput = FileHandle.nullDevice
        shell.standardOutput = FileHandle.nullDevice
        try shell.run()
        shell.waitUntilExit()
        precondition(shell.terminationStatus == 19)
        let actual = try String(contentsOfFile: dir + "/actual", encoding: .utf8)
        let message = try String(contentsOfFile: dir + "/message", encoding: .utf8)
        precondition(actual == dir && message == "it's ok\n")
        precondition(!FileManager.default.fileExists(atPath: script.path))
        print("PASS live failure actions, correct worktree, shell quoting and cleanup")
    }

    static func checkAutorun() {
        let app = Rack()
        var status = SMAppService.Status.notRegistered
        var openedSettings = false
        app.autorun = Autorun(status: { status }, register: { status = .enabled },
                              unregister: { status = .notRegistered }, openSettings: { openedSettings = true })
        func options(_ selected: String) -> NSMenu {
            app.rebuild(modifiers: .option)
            let item = app.menu.item(withTitle: "Autorun")!
            precondition(item.state == .off && item.image == nil && item.hasSubmenu)
            let sub = item.submenu!
            precondition(titles(sub) == ["On", "Off"])
            precondition(sub.items.filter { $0.state == .on }.map(\.title) == [selected])
            return sub
        }
        let off = options("Off")
        let width = app.menu.size.width
        off.performActionForItem(at: 1)
        precondition(status == .notRegistered)
        off.performActionForItem(at: 0)
        precondition(status == .enabled)
        let on = options("On")
        precondition(app.menu.size.width == width)
        on.performActionForItem(at: 0)
        precondition(status == .enabled)
        on.performActionForItem(at: 1)
        precondition(status == .notRegistered)
        status = .enabled
        _ = options("On")
        status = .requiresApproval
        let pending = options("Off")
        pending.performActionForItem(at: 1)
        precondition(!openedSettings)
        pending.performActionForItem(at: 0)
        precondition(openedSettings && status == .requiresApproval)
        openedSettings = false
        status = .notRegistered
        app.autorun.register = { status = .requiresApproval }
        options("Off").performActionForItem(at: 0)
        precondition(openedSettings)
        _ = options("Off")
        app.rebuild(modifiers: [])
        precondition(app.menu.item(withTitle: "Autorun") == nil && app.jobs.isEmpty)
        print("PASS Autorun submenu, On/Off selection, approval, Option-only visibility, width", width)
    }
}
