import Foundation

public struct SpotTest: Sendable {
    static let limit: TimeInterval = 900

    let folder: URL
    let name: String
    let command: String?

    init(folder: URL) {
        let manifest = Manifest(folder: folder)
        self.folder = folder
        name = manifest.title ?? manifest.id ?? folder.deletingPathExtension().lastPathComponent
        command = manifest.test
    }

    func run() async throws -> String {
        guard let command else { return "\(name) has no tests. Name the command that runs them in test of its spot.toml.\n" }
        let process = ScriptProcess(url: URL(fileURLWithPath: "/bin/sh"), arguments: ["-c", command], limit: Self.limit, folder: folder)
        do {
            for try await _ in process.start() {}
        } catch {
            let line = process.errors.split(separator: "\n").last.map(String.init) ?? (error as? SpotError)?.reason ?? ""
            throw SpotError.failed(1, "The tests of \(name) failed: \(line)")
        }
        return "\(name) passes its tests.\n"
    }
}
