import XCTest
@testable import OpenspotCore

final class LookStashTests: XCTestCase {
    private var folder: URL!
    private var config: ConfigFile!
    private var stash: LookStash!

    override func setUpWithError() throws {
        folder = try temporaryFolder()
        config = ConfigFile(url: folder.appendingPathComponent("config.toml"))
        let theme = folder.appendingPathComponent("themes/Water.theme")
        try FileManager.default.createDirectory(at: theme, withIntermediateDirectories: true)
        stash = LookStash(theme: theme, config: config, looks: folder.appendingPathComponent("looks"))
    }

    private func skin(_ material: String, name: String = "Water") throws -> URL {
        let skin = folder.appendingPathComponent("skins/\(name).skin")
        try FileManager.default.createDirectory(at: skin, withIntermediateDirectories: true)
        try "material = \"\(material)\"\ntheme = \"Water\"\n".write(to: skin.appendingPathComponent(Skin.file), atomically: true, encoding: .utf8)
        return skin
    }

    private func material(of skin: URL) throws -> Skin.Material {
        try Skin(folder: skin).material
    }

    func testAChangeLeftUnsavedStepsAsideSoTheSavedLookShowsAndComesBackOnTheNextEdit() throws {
        let skin = try skin("soft")
        try config.change { $0.set(skin: skin.path) }
        _ = try stash.keep()
        _ = try self.skin("hard")

        XCTAssertTrue(try stash.setAside(LookStash.Pending()))

        XCTAssertEqual(try material(of: skin), .soft)
        XCTAssertTrue(stash.readIsEdited())
        _ = try stash.keep()
        XCTAssertEqual(try material(of: skin), .hard)
    }

    func testALookLeftWithNoChangeKeepsNoStash() throws {
        let skin = try skin("soft")
        try config.change { $0.set(skin: skin.path) }
        _ = try stash.keep()

        XCTAssertFalse(try stash.setAside(LookStash.Pending()))

        XCTAssertFalse(stash.readIsEdited())
        XCTAssertFalse(FileManager.default.fileExists(atPath: folder.appendingPathComponent("themes/Water.theme/stash").path))
    }

    func testRestorePutsTheSavedLookBack() throws {
        let skin = try skin("soft")
        try config.change { $0.set(skin: skin.path) }
        _ = try stash.keep()
        _ = try self.skin("hard")

        try stash.restore()

        XCTAssertEqual(try material(of: skin), .soft)
    }

    func testWordsLeftUnsavedComeBackOnTheNextEdit() throws {
        _ = try stash.keep()

        try stash.setAside(LookStash.Pending(words: ["dark.accent", "#FF0000"], title: "Sea"))

        XCTAssertTrue(stash.readIsEdited())
        XCTAssertEqual(try stash.keep(), LookStash.Pending(words: ["dark.accent", "#FF0000"], title: "Sea"))
    }

    func testASkinMadeDuringAnEditIsTakenOffUntilTheNextEdit() throws {
        _ = try stash.keep()
        let skin = try skin("soft")
        try config.change { $0.set(skin: skin.path) }

        try stash.setAside(LookStash.Pending())

        XCTAssertNil(config.read().skin)
        XCTAssertFalse(FileManager.default.fileExists(atPath: skin.path))
        _ = try stash.keep()
        XCTAssertEqual(config.read().skin, skin.path)
        XCTAssertEqual(try material(of: skin), .soft)
    }
}
