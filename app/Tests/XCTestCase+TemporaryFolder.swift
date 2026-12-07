import XCTest

extension XCTestCase {
    @nonobjc func temporaryFolder(named name: String = "openspot-\(UUID().uuidString)") throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(name, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: folder) }
        return folder
    }
}
