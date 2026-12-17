import Foundation

struct FileLock: Sendable {
    private static let pause: Duration = .milliseconds(20)

    private let folder: URL
    private let url: URL
    private let refused: URL

    init(beside file: URL, namesItself: Bool = false) {
        folder = file.deletingLastPathComponent()
        url = folder.appendingPathComponent(".\(file.lastPathComponent).lock")
        refused = namesItself ? url : folder
    }

    func hold<Result>(_ work: () throws -> Result) throws -> Result {
        let lock = try open()
        defer { close(lock) }
        flock(lock, LOCK_EX)
        return try work()
    }

    func hold<Result>(_ work: () async throws -> Result) async throws -> Result {
        let lock = try open()
        defer { close(lock) }
        while flock(lock, LOCK_EX | LOCK_NB) != 0 { try await Task.sleep(for: Self.pause) }
        return try await work()
    }

    private func open() throws -> Int32 {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let lock = Foundation.open(url.path, O_RDWR | O_CREAT | O_CLOEXEC, 0o644)
        guard lock >= 0 else { throw CocoaError(.fileWriteNoPermission, userInfo: [NSFilePathErrorKey: refused.path]) }
        return lock
    }

    private func close(_ lock: Int32) {
        flock(lock, LOCK_UN)
        Foundation.close(lock)
    }
}
