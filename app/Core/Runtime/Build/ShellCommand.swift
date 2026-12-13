import Foundation

struct ShellCommand: Sendable {
    static let limit: TimeInterval = 900

    let text: String
    let folder: URL

    func run(failing what: String) async throws {
        let process = ScriptProcess(url: URL(fileURLWithPath: "/bin/sh"), arguments: ["-c", text], limit: Self.limit, folder: folder)
        do {
            for try await _ in process.start() {}
        } catch {
            let line = process.errors.split(separator: "\n").last.map(String.init) ?? (error as? SpotError)?.reason ?? ""
            throw SpotError.failed(1, "\(what) failed: \(line)")
        }
    }
}
