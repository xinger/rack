import AppKit

enum TerminalCommand {
    static func make(path: String, command: String) throws -> URL {
        let manager = FileManager.default
        let file = manager.temporaryDirectory.appendingPathComponent("rack-\(UUID().uuidString).command")
        // Pass the directory and the user's command as distinct positional parameters.
        let run = #"""
        builtin cd -q -- "$1" || exit 1
        print -r -- "$PWD"
        print -r -- "$ $2"
        ( eval "$2" )
        result=$?
        print -r -- "[Exit code $result]"
        if [[ -t 0 ]]; then exec /bin/zsh -il; fi
        exit "$result"
        """#
        let script = """
        #!/bin/zsh -f
        /bin/rm -f -- "$0"
        exec /bin/zsh -lic \(quote(run)) rack \(quote(path)) \(quote(command))

        """
        guard manager.createFile(atPath: file.path, contents: Data(script.utf8),
                                 attributes: [.posixPermissions: 0o700]) else { throw CocoaError(.fileWriteUnknown) }
        return file
    }

    static func open(path: String, command: String) {
        do {
            let workspace = NSWorkspace.shared
            guard let terminal = workspace.urlForApplication(withBundleIdentifier: "com.apple.Terminal") else {
                throw CocoaError(.fileNoSuchFile)
            }
            let file = try make(path: path, command: command)
            workspace.open([file], withApplicationAt: terminal, configuration: .init()) { _, error in
                guard let error else { return }
                try? FileManager.default.removeItem(at: file)
                DispatchQueue.main.async { NSAlert(error: error).runModal() }
            }
        } catch {
            NSAlert(error: error).runModal()
        }
    }

    private static func quote(_ text: String) -> String {
        "'" + text.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }
}
