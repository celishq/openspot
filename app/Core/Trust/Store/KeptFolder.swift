import Foundation

struct KeptFolder {
    let url: URL

    func replace<T>(_ fill: (_ kept: URL, _ work: URL) async throws -> T) async throws -> T {
        let parent = url.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: parent, withIntermediateDirectories: true)
        let work = try FileManager.default.url(for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: parent, create: true)
        defer { try? FileManager.default.removeItem(at: work) }
        let kept = work.appendingPathComponent("kept", isDirectory: true)
        try FileManager.default.createDirectory(at: kept, withIntermediateDirectories: true)
        let value = try await fill(kept, work)
        try Task.checkCancellation()
        if FileManager.default.fileExists(atPath: url.path) { try FileManager.default.moveItem(at: url, to: work.appendingPathComponent("old", isDirectory: true)) }
        try FileManager.default.moveItem(at: kept, to: url)
        return value
    }
}
