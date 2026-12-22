import Foundation

struct LocalServerLinks {
    private(set) var url: URL?
    private var pending = Data()
    private static let ansi = try! NSRegularExpression(pattern: "\u{1b}\\[[0-?]*[ -/]*[@-~]")
    private static let address = try! NSRegularExpression(
        pattern: #"(?i)(?:^\s*|\b(?:local|listening|running|started|available|ready|serving)(?:\s+(?:at|on))?\s*:?\s+)(https?://[^\s<>"']+)"#
    )

    mutating func consume(_ chunk: Data) {
        // A pipe can split a URL, a port number or a color escape across reads.
        pending.append(chunk)
        while let end = pending.firstIndex(where: { $0 == 10 || $0 == 13 }) {
            let line = pending[..<end]
            if line.count < 8192, let link = Self.parse(String(decoding: line, as: UTF8.self)) {
                url = link
            }
            pending.removeSubrange(...end)
        }
        if pending.count > 8192 { pending.removeAll() }
    }

    private static func parse(_ line: String) -> URL? {
        guard line.localizedCaseInsensitiveContains("http") else { return nil }
        let clean = ansi.stringByReplacingMatches(in: line, range: NSRange(line.startIndex..., in: line), withTemplate: "")
        guard let match = address.firstMatch(in: clean, range: NSRange(clean.startIndex..., in: clean)),
              let range = Range(match.range(at: 1), in: clean),
              var parts = URLComponents(string: String(clean[range])),
              parts.user == nil, parts.password == nil, let host = parts.host?.lowercased(),
              let port = parts.port, (1...65535).contains(port) else { return nil }
        switch host {
        case "localhost", "127.0.0.1", "[::1]", "::1": break
        case "0.0.0.0", "[::]", "::": parts.host = "localhost"
        default: return nil
        }
        return parts.url
    }
}
