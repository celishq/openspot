import XCTest
@testable import OpenspotCore

final class ProgramFileTests: XCTestCase {
    func testAFileIsAProgramByItsOwnMarkAlsoThroughALink() throws {
        let folder = try temporaryFolder()
        let program = folder.appendingPathComponent("run.sh"), link = folder.appendingPathComponent("link"), words = folder.appendingPathComponent("words.txt"), other = folder.appendingPathComponent("other.sh")
        for file in [program, words, other] { try Data("x".utf8).write(to: file) }
        try FileManager.default.setAttributes([.posixPermissions: 0o711], ofItemAtPath: program.path)
        try FileManager.default.setAttributes([.posixPermissions: 0o655], ofItemAtPath: other.path)
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: program)

        XCTAssertTrue(FileManager.default.isProgram(atPath: program.path))
        XCTAssertTrue(FileManager.default.isProgram(atPath: link.path))
        XCTAssertFalse(FileManager.default.isProgram(atPath: words.path))
        XCTAssertFalse(FileManager.default.isProgram(atPath: other.path))
        XCTAssertFalse(FileManager.default.isProgram(atPath: folder.appendingPathComponent("none").path))
    }
}
