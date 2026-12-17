import XCTest
@testable import OpenspotCore

final class SkinCallTests: XCTestCase {
    private func api(_ config: URL, app: FakeRunningApp) -> CommandAPI {
        let places = AppPlaces(environment: ["OPENSPOT_CONFIG": config.path], home: config, defaults: UserDefaults(suiteName: "openspot-test-\(UUID().uuidString)") ?? .standard, defaultConfig: nil)
        return CommandAPI(mac: Mac(), places: places, app: app)
    }

    private func answer(_ api: CommandAPI, _ arguments: [String]) async throws -> CommandAnswer {
        try await XCTUnwrap(api.work(for: .test(arguments)))()
    }

    private func skin(in folder: URL) throws -> URL {
        let skin = folder.appendingPathComponent("Fur.skin")
        try FileManager.default.createDirectory(at: skin, withIntermediateDirectories: true)
        try "picture = \"fur.png\"\nmaterial = \"soft\"\n".write(to: skin.appendingPathComponent("skin.toml"), atomically: true, encoding: .utf8)
        try skin.appendingPathComponent("fur.png").writePicture()
        return skin
    }

    func testUseKeepsTheSkinInTheConfigAndTheAppWearsIt() async throws {
        let config = try temporaryFolder()
        let app = FakeRunningApp()
        let api = api(config, app: app)
        let skin = try skin(in: config)

        let used = try await answer(api, ["skin", "use", skin.path])
        let worn = await app.skins
        let kept = ConfigFile(url: config.appendingPathComponent("config.toml")).read()
        XCTAssertEqual(used.output, "Openspot wears the skin Fur.\n")
        XCTAssertEqual(worn.map { $0?.material }, [.soft])
        XCTAssertEqual(kept.skin, skin.path)
        XCTAssertEqual(kept.faults, [])
    }

    func testOffGivesTheGlassBack() async throws {
        let config = try temporaryFolder()
        let app = FakeRunningApp()
        let api = api(config, app: app)
        _ = try await answer(api, ["skin", "use", try skin(in: config).path])

        let off = try await answer(api, ["skin", "off"])
        let worn = await app.skins
        XCTAssertEqual(off.output, "Took the skin off.\n")
        XCTAssertEqual(worn.count, 2)
        XCTAssertNil(try XCTUnwrap(worn.last))
        XCTAssertNil(ConfigFile(url: config.appendingPathComponent("config.toml")).read().skin)
    }

    func testABrokenSkinChangesNothing() async throws {
        let config = try temporaryFolder()
        let app = FakeRunningApp()

        let answer = try await answer(api(config, app: app), ["skin", "use", config.appendingPathComponent("gone").path])
        let worn = await app.skins
        XCTAssertEqual(answer.code, 1)
        XCTAssertTrue(answer.errors.contains("has no skin.toml"), answer.errors)
        XCTAssertEqual(worn.count, 0)
    }

    func testAFileThatIsNoPictureChangesNothing() async throws {
        let config = try temporaryFolder()
        let app = FakeRunningApp()
        let skin = try skin(in: config)
        try Data("text".utf8).write(to: skin.appendingPathComponent("fur.png"))

        let answer = try await answer(api(config, app: app), ["skin", "use", skin.path])
        let worn = await app.skins
        XCTAssertEqual(answer.code, 1)
        XCTAssertTrue(answer.errors.contains("cannot read the picture fur.png"), answer.errors)
        XCTAssertEqual(worn.count, 0)
        XCTAssertNil(ConfigFile(url: config.appendingPathComponent("config.toml")).read().skin)
    }

    func testASpotWearsALookOfTheSkinThenNoneThenTheLookOfAllSpots() async throws {
        let config = try temporaryFolder()
        let api = api(config, app: FakeRunningApp())
        let skin = try skin(in: config)
        let look = config.appendingPathComponent("looks/Water.look")
        try FileManager.default.createDirectory(at: look, withIntermediateDirectories: true)
        try "lay = \"cards\"\n".write(to: look.appendingPathComponent("look.toml"), atomically: true, encoding: .utf8)
        _ = try await answer(api, ["skin", "use", skin.path])

        let used = try await answer(api, ["skin", "use", look.path, "--spot", "weather"])
        XCTAssertEqual(used.output, "The spot weather wears the look Water.\n")
        XCTAssertEqual(try Skin(folder: skin).cardLooks, ["weather": .worn("Water")])

        _ = try await answer(api, ["skin", "off", "--spot", "weather"])
        XCTAssertEqual(try Skin(folder: skin).cardLooks, ["weather": .plain])

        let followed = try await answer(api, ["skin", "follow", "weather"])
        XCTAssertEqual(followed.output, "The spot weather wears the look of all spots.\n")
        XCTAssertEqual(try Skin(folder: skin).cardLooks, [:])
    }

    func testASpotWearsOnlyALookAndOnlyOverASkin() async throws {
        let config = try temporaryFolder()
        let api = api(config, app: FakeRunningApp())
        let skin = try skin(in: config)

        let bare = try await answer(api, ["skin", "off", "--spot", "weather"])
        XCTAssertEqual(bare.code, 1)
        XCTAssertTrue(bare.errors.contains("Openspot wears no skin"), bare.errors)

        _ = try await answer(api, ["skin", "use", skin.path])
        let wrong = try await answer(api, ["skin", "use", skin.path, "--spot", "weather"])
        XCTAssertEqual(wrong.code, 1)
        XCTAssertTrue(wrong.errors.contains("A spot wears a look"), wrong.errors)
    }

    func testEditOpensTheEditorOfASpotAndSaysWhenTheSpotIsGone() async throws {
        let app = FakeRunningApp()
        let api = api(try temporaryFolder(), app: app)

        _ = try await answer(api, ["skin", "edit", "weather"])
        let gone = try await answer(api, ["skin", "edit", "gone"])

        let opened = await app.opened
        XCTAssertEqual(opened, ["skin weather", "skin gone"])
        XCTAssertNotEqual(gone.code, 0)
    }

    func testShowPrintsTheFolderInUse() async throws {
        let config = try temporaryFolder()
        let api = api(config, app: FakeRunningApp())
        let skin = try skin(in: config)
        let none = try await answer(api, ["skin", "show"])
        _ = try await answer(api, ["skin", "use", skin.path])

        let shown = try await answer(api, ["skin", "show"])
        XCTAssertEqual(none.output, "")
        XCTAssertEqual(shown.output, "\(skin.path)\n")
    }

    func testOpenShowsTheSkinsAndHandsThemAPicture() async throws {
        let config = try temporaryFolder()
        let app = FakeRunningApp()
        let api = api(config, app: app)

        _ = try await answer(api, ["skin", "open"])
        _ = try await answer(api, ["skin", "open", "/a/fur.png"])
        let gone = try await answer(api, ["skin", "open", "/a/gone.png"])

        let opened = await app.opened
        XCTAssertEqual(opened, ["skins", "skins fur.png", "skins gone.png"])
        XCTAssertEqual(gone.code, 1)
        XCTAssertTrue(gone.errors.contains("cannot read the picture gone.png"), gone.errors)
    }

    func testASpotNeedsTheUseAppToChangeTheSkin() {
        XCTAssertEqual(CommandLineCall(arguments: ["skin", "use", "/a"])?.rule.use, .app)
        XCTAssertEqual(CommandLineCall(arguments: ["skin", "off"])?.rule.use, .app)
        XCTAssertEqual(CommandLineCall(arguments: ["skin", "open", "/a.png"])?.rule.use, .app)
        XCTAssertNil(CommandLineCall(arguments: ["skin", "show"])?.rule.use)
    }
}
