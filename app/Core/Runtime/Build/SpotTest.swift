import Foundation

public struct SpotTest: Sendable {
    static let folderName = "tests"

    let name: String
    let command: ShellCommand?

    init(folder: URL) {
        let manifest = Manifest(folder: folder)
        name = manifest.title ?? manifest.id ?? folder.deletingPathExtension().lastPathComponent
        command = manifest.test.map { ShellCommand(text: $0, folder: folder) }
    }

    func run() async throws -> String {
        guard let command else { return "\(name) has no tests. Name the command that runs them in test of its spot.toml.\n" }
        try await command.run(failing: "The tests of \(name)")
        return "\(name) passes its tests.\n"
    }
}
