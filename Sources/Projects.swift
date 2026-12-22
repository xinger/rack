import Foundation

struct Project: Codable, Equatable {
    var id = UUID()
    var name: String
    var path: String
    var command: String

    static let config = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("rack/projects.json")

    static func load(from url: URL = config) throws -> [Project] {
        do { return try JSONDecoder().decode([Project].self, from: Data(contentsOf: url)) }
        catch CocoaError.fileReadNoSuchFile { return [] }
    }

    static func save(_ projects: [Project], to url: URL = config) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true,
                                                attributes: [.posixPermissions: 0o700])
        try JSONEncoder().encode(projects).write(to: url, options: .atomic)
    }

    static func suggestedCommand(_ path: String) -> String {
        for (file, cmd) in [("pnpm-lock.yaml", "pnpm dev"), ("yarn.lock", "yarn dev"),
                            ("bun.lock", "bun dev"), ("bun.lockb", "bun dev")] {
            if FileManager.default.fileExists(atPath: path + "/" + file) { return cmd }
        }
        return "npm run dev"
    }
}

struct Tree {
    let name: String
    let path: String
}

enum Git {
    static func others(_ path: String) -> [Tree] {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/git")
        proc.arguments = ["-C", path, "worktree", "list", "--porcelain", "-z"]
        let pipe = Pipe()
        proc.standardOutput = pipe
        proc.standardError = FileHandle.nullDevice
        proc.standardInput = FileHandle.nullDevice
        do { try proc.run() } catch { return [] }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        proc.waitUntilExit()
        guard proc.terminationStatus == 0 else { return [] }
        let records = String(decoding: data, as: UTF8.self).components(separatedBy: "\0\0")
        let entries: [Tree] = records.compactMap { record in
            let fields = record.components(separatedBy: "\0")
            guard let first = fields.first, first.hasPrefix("worktree "), !fields.contains("bare"),
                  !fields.contains(where: { $0.hasPrefix("prunable") }) else { return nil }
            let folder = URL(fileURLWithPath: String(first.dropFirst(9))).resolvingSymlinksInPath()
            let prefix = "branch refs/heads/"
            let branch = fields.first { $0.hasPrefix(prefix) }.map { String($0.dropFirst(prefix.count)) }
            return Tree(name: branch ?? folder.lastPathComponent + " · detached", path: folder.path)
        }
        let current = URL(fileURLWithPath: path).resolvingSymlinksInPath().path
        guard let base = entries.filter({ current == $0.path || current.hasPrefix($0.path + "/") })
            .max(by: { $0.path.count < $1.path.count }) else { return [] }
        let suffix = current.dropFirst(base.path.count)
        return entries.compactMap { entry in
            let directory = entry.path + suffix
            var isDir: ObjCBool = false
            guard entry.path != base.path, FileManager.default.fileExists(atPath: directory, isDirectory: &isDir),
                  isDir.boolValue else { return nil }
            return Tree(name: entry.name, path: directory)
        }
    }
}
