import XCTest
@testable import OpenspotCore

final class FileLockTests: XCTestCase {
    func testOneHolderWorksAtATimeWhetherItBlocksOrWaits() async throws {
        let file = try temporaryFolder().appendingPathComponent("new/count")
        let lock = FileLock(beside: file)
        let add: @Sendable () throws -> Void = {
            let count = (try? String(contentsOf: file, encoding: .utf8)).flatMap(Int.init) ?? 0
            try String(count + 1).write(to: file, atomically: true, encoding: .utf8)
        }

        try await withThrowingTaskGroup(of: Void.self) { group in
            for turn in 0..<60 {
                group.addTask { [hold = { @Sendable () throws in try lock.hold(add) }] in
                    if turn.isMultiple(of: 2) { try hold() } else { try await lock.hold { () async throws in try add() } }
                }
            }
            try await group.waitForAll()
        }

        XCTAssertEqual(try String(contentsOf: file, encoding: .utf8), "60")
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: file.deletingLastPathComponent().path).sorted(), [".count.lock", "count"])
    }

    func testALockIsFreeAgainAfterItsWorkFails() throws {
        let lock = FileLock(beside: try temporaryFolder().appendingPathComponent("kept.toml"))

        XCTAssertThrowsError(try lock.hold { throw CocoaError(.fileReadCorruptFile) })
        XCTAssertEqual(try lock.hold { 1 }, 1)
    }

    func testAFolderThatTakesNoFileIsNamedUnlessTheLockNamesItself() throws {
        let folder = try temporaryFolder()
        try FileManager.default.setAttributes([.posixPermissions: 0o500], ofItemAtPath: folder.path)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: folder.path) }
        let file = folder.appendingPathComponent("kept.toml")
        let refused = { (lock: FileLock) in
            do { try lock.hold {} } catch { return (error as? CocoaError)?.filePath }
            return nil
        }

        XCTAssertEqual(refused(FileLock(beside: file)), folder.path)
        XCTAssertEqual(refused(FileLock(beside: file, namesItself: true)), folder.appendingPathComponent(".kept.toml.lock").path)
    }
}
