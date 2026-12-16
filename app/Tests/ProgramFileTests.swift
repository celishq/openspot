import XCTest
@testable import OpenspotCore

final class ProgramFileTests: XCTestCase {
    func testAFileIsAProgramByItsOwnMarkAlsoThroughALink() throws {
        let folder = try temporaryFolder()
        let program = folder.appendingPathComponent("run.sh"), link = folder.appendingPathComponent("link"), words = folder.appendingPathComponent("words.txt")
        for file in [program, words] { try Data("x".utf8).write(to: file) }
        try FileManager.default.setAttributes([.posixPermissions: 0o611], ofItemAtPath: program.path)
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: program)

        XCTAssertTrue(FileManager.default.isProgram(atPath: program.path))
        XCTAssertTrue(FileManager.default.isProgram(atPath: link.path))
        XCTAssertFalse(FileManager.default.isProgram(atPath: words.path))
        XCTAssertFalse(FileManager.default.isProgram(atPath: folder.appendingPathComponent("none").path))
    }
}
