import Foundation

public struct PlaygroundFrames: Sendable {
    static let fileExtension = "frame"

    let folder: URL

    public init(folder: URL) {
        self.folder = folder
    }

    func read(as kind: PlaygroundPlace.Kind = .mine) -> [PlaygroundPage] {
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        return files.filter { $0.pathExtension == Self.fileExtension }
            .sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
            .map { PlaygroundPage(PlaygroundPlace(kind, $0.deletingPathExtension().lastPathComponent), text: (try? String(contentsOf: $0, encoding: .utf8)) ?? "") }
    }

    func write(_ text: String, named name: String) {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try? text.write(to: file(named: name), atomically: true, encoding: .utf8)
    }

    func remove(named name: String) {
        try? FileManager.default.removeItem(at: file(named: name))
    }

    private func file(named name: String) -> URL {
        folder.appendingPathComponent(name).appendingPathExtension(Self.fileExtension)
    }
}
