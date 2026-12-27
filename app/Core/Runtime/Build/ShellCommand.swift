import Foundation

struct ShellCommand: Sendable {
    static let limit: TimeInterval = 900

    let text: String
    let folder: URL
    var limit = Self.limit

    func run(failing what: String) async throws {
        let process = ScriptProcess(url: URL(fileURLWithPath: "/bin/sh"), arguments: ["-c", text], limit: limit, folder: folder)
        do {
            for try await _ in process.start() {}
        } catch {
            var line = SpotError.reason(of: error)
            if case SpotError.failed = error { line = process.errors.split(separator: "\n").last.map(String.init) ?? line }
            throw SpotError.failed(1, "\(what) failed: \(line)")
        }
    }
}
