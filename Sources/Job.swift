import Foundation
import Darwin

final class Job {
    let path: String
    let command: String
    private var process: Process?
    private var bytes = Data()
    private(set) var stopping = false
    private(set) var failed = false
    var changed: () -> Void = {}
    var active: Bool { process != nil }
    var output: String { String(decoding: bytes, as: UTF8.self) }
    private var links = LocalServerLinks()
    var serverURL: URL? { active && !stopping ? links.url : nil }

    init(path: String, command: String) {
        self.path = path
        self.command = command
    }

    func start() {
        guard !active else { return }
        failed = false
        bytes.removeAll()
        links = LocalServerLinks()
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/bin/zsh")
        task.currentDirectoryURL = URL(fileURLWithPath: path)
        // Keep shell startup files (nvm, Homebrew) but run commands in one process group.
        task.arguments = ["-lic", #"unsetopt monitor; builtin cd -q -- "$1" || exit 1; eval "$2""#, "rack", path, command]
        task.standardInput = FileHandle.nullDevice
        let pipe = Pipe()
        task.standardOutput = pipe
        task.standardError = pipe
        let reader = pipe.fileHandleForReading
        reader.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            if data.isEmpty { handle.readabilityHandler = nil; return }
            DispatchQueue.main.async { self?.append(data) }
        }
        task.terminationHandler = { [weak self] finished in
            DispatchQueue.main.async { self?.finished(finished) }
        }
        do {
            try task.run()
            process = task
        } catch {
            reader.readabilityHandler = nil
            failed = true
            append(Data(error.localizedDescription.utf8))
        }
        changed()
    }

    func stop() {
        guard let task = process, !stopping else { return }
        stopping = true
        let pid = task.processIdentifier
        if pid > 1 && getpgid(pid) == pid {
            kill(-pid, SIGTERM)
        } else if task.isRunning {
            task.terminate()
        }
        changed()
        finishGroup(task, remaining: 20)
    }

    private func append(_ data: Data) {
        bytes.append(data)
        if bytes.count > 131072 { bytes = Data(bytes.suffix(98304)) }
        let previous = serverURL
        links.consume(data)
        if previous != serverURL { changed() }
    }

    private func finished(_ task: Process) {
        guard process === task, !stopping else { return }
        failed = task.terminationStatus != 0
        append(Data("\n[Exit code \(task.terminationStatus)]\n".utf8))
        if kill(-task.processIdentifier, 0) == 0 {
            stop()
        } else {
            process = nil
            changed()
        }
    }

    private func finishGroup(_ task: Process, remaining: Int) {
        guard process === task else { return }
        let pid = task.processIdentifier
        let alive = pid > 1 && kill(-pid, 0) == 0
        if remaining == 0 {
            if alive { kill(-pid, SIGKILL) }
            else if task.isRunning { kill(pid, SIGKILL) }
        }
        if remaining == 0 || (!alive && !task.isRunning) {
            process = nil
            stopping = false
            changed()
        } else {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
                self?.finishGroup(task, remaining: remaining - 1)
            }
        }
    }
}
