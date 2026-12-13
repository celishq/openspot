import Foundation

public struct SpotBuild: Sendable {
    let folder: URL
    let id: String
    let name: String
    let command: ShellCommand
    let program: URL

    init?(folder: URL) {
        let manifest = Manifest(folder: folder)
        guard let command = manifest.build, let main = manifest.main else { return nil }
        self.folder = folder
        id = manifest.id ?? folder.deletingPathExtension().lastPathComponent
        name = manifest.title ?? id
        self.command = ShellCommand(text: command, folder: folder)
        program = folder.appendingPathComponent(main)
    }

    func isDue() -> Bool {
        guard let built = Self.date(of: program) else { return true }
        let skipped = [program.standardizedFileURL.path, folder.appendingPathComponent(SpotPackage.testsFolder).standardizedFileURL.path]
        let files = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: [.contentModificationDateKey], options: [.skipsHiddenFiles])
        while let file = files?.nextObject() as? URL {
            let path = file.standardizedFileURL.path
            if path == skipped[1] { files?.skipDescendants() }
            if !skipped.contains(path), let date = Self.date(of: file), date > built { return true }
        }
        return false
    }

    func run() async throws {
        try await command.run(failing: "The build of \(id)")
    }

    private static func date(of file: URL) -> Date? {
        try? file.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
    }
}
