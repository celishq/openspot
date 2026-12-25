import XCTest
@testable import OpenspotCore

final class CodexConfigTests: XCTestCase {
    private var home: URL!

    private var config: CodexConfig { CodexConfig(home: home, folder: URL(fileURLWithPath: "/me/spots")) }

    override func setUpWithError() throws {
        home = try temporaryFolder()
        try FileManager.default.createDirectory(at: home.appendingPathComponent(".codex"), withIntermediateDirectories: true)
    }

    private func text() throws -> String {
        try String(contentsOf: config.url, encoding: .utf8)
    }

    private func write(_ text: String) throws {
        try text.write(to: config.url, atomically: true, encoding: .utf8)
    }

    func testAllowAddsTheFolderBesideEachChoiceOfThePersonAndForbidTakesOnlyThatBack() throws {
        let forms = [
            ("", "[sandbox_workspace_write]\nwritable_roots = [\"/me/spots\"]\n"),
            ("# mine\n[sandbox_workspace_write]\nnetwork_access = true\n\n[tools]\na = 1\n", "# mine\n[sandbox_workspace_write]\nwritable_roots = [\"/me/spots\"]\nnetwork_access = true\n\n[tools]\na = 1\n"),
            ("[sandbox_workspace_write] # w\nwritable_roots = [\"/a\"] # b\n", "[sandbox_workspace_write] # w\nwritable_roots = [\"/me/spots\", \"/a\"] # b\n"),
            ("[sandbox_workspace_write]\nwritable_roots = [\n  \"/a\",\n]\n[x]\n", "[sandbox_workspace_write]\nwritable_roots = [\"/me/spots\", \n  \"/a\",\n]\n[x]\n")
        ]
        for (before, after) in forms {
            try write(before)

            try config.allow()
            try config.allow()

            XCTAssertEqual(try text(), after)
            XCTAssertTrue(config.allows())

            try config.forbid()

            XCTAssertEqual(try text(), before)
            XCTAssertFalse(config.allows())
        }
    }

    func testAFileWithPermissionsOfItsOwnStaysAndSaysWhatToDo() throws {
        for own in ["default_permissions = \"mine\"\n", "sandbox_workspace_write = { network_access = true }\n", "sandbox_workspace_write.network_access = true\n"] {
            try write(own)

            XCTAssertThrowsError(try config.allow()) { XCTAssertTrue(($0 as? SpotError)?.reason.contains("Let Codex write to /me/spots there") == true) }

            XCTAssertEqual(try text(), own)
        }
        try write("default_permissions = \"mine\"\n[permissions.mine.filesystem]\n\"/me/spots\" = \"write\"\n")
        XCTAssertTrue(config.allows())
        try config.allow()
    }

    func testALinkedFileStaysALinkAndKeepsItsRights() throws {
        let file = home.appendingPathComponent("dotfiles.toml")
        try "a = 1\n".write(to: file, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o640], ofItemAtPath: file.path)
        try FileManager.default.createSymbolicLink(at: config.url, withDestinationURL: file)

        try config.allow()

        XCTAssertEqual(try FileManager.default.destinationOfSymbolicLink(atPath: config.url.path), file.path)
        XCTAssertEqual(try FileManager.default.attributesOfItem(atPath: file.path)[.posixPermissions] as? Int, 0o640)
    }
}
