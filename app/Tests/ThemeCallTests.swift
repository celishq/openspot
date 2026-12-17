import XCTest
@testable import OpenspotCore

final class ThemeCallTests: XCTestCase {
    private func api(_ config: URL, app: FakeRunningApp, theme: URL? = nil) -> CommandAPI {
        let trash = config.appendingPathComponent("Trash")
        let places = AppPlaces(environment: ["OPENSPOT_CONFIG": config.path], home: config, defaults: UserDefaults(suiteName: "openspot-test-\(UUID().uuidString)") ?? .standard, trash: { url in
            try FileManager.default.createDirectory(at: trash, withIntermediateDirectories: true)
            try FileManager.default.moveItem(at: url, to: trash.appendingPathComponent(url.lastPathComponent))
        }, defaultConfig: nil)
        return CommandAPI(mac: Mac(theme: theme ?? alone(in: config)), places: places, app: app)
    }

    private func alone(in config: URL) -> URL {
        let file = config.appendingPathComponent("app-themes/openspot.theme/theme.toml")
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? FileManager.default.copyItem(at: Repo.theme, to: file)
        return file
    }

    private func answer(_ api: CommandAPI, _ arguments: [String]) async throws -> CommandAnswer {
        try await XCTUnwrap(api.work(for: .test(arguments)))()
    }

    func testEachVerbAnswersAndTheAppDrawsWithTheThemeInUse() async throws {
        let config = try temporaryFolder()
        let app = FakeRunningApp()
        let api = api(config, app: app)

        let made = try await answer(api, ["theme", "new"])
        let copied = try await answer(api, ["theme", "duplicate", "Openspot"])
        let renamed = try await answer(api, ["theme", "rename", "Openspot copy", "Dusk"])
        let used = try await answer(api, ["theme", "use", "Theme 2"])
        let list = try await answer(api, ["theme", "list"])
        let json = try await answer(api, ["theme", "list", "--json"])
        let deleted = try await answer(api, ["theme", "delete", "Theme 2"])

        XCTAssertEqual(made.output, "Made the theme Theme 2, and switched to it.\n")
        XCTAssertEqual(copied.output, "Made the theme Openspot copy, and switched to it.\n")
        XCTAssertEqual(renamed.output, "Renamed the theme Openspot copy to Dusk.\n")
        XCTAssertEqual(used.output, "Switched to the theme Theme 2.\n")
        XCTAssertEqual(Self.names(list.output), "item=Openspot\nbuiltin=true\n\nitem=Dusk\n\nitem=Theme 2\nused=true\n\n")
        XCTAssertTrue(json.output.hasPrefix(#"[{"builtin":true,"#), json.output)
        XCTAssertEqual(deleted.output, "Moved the theme Theme 2 to the Trash, and switched to the theme Openspot.\n")
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: config.appendingPathComponent("Trash").path), ["Theme 2.theme"])
        let themes = await app.themes
        XCTAssertEqual(themes.count, 4)
        XCTAssertEqual(themes.map(\.faults), [[], [], [], []])
    }

    func testASetChangesOneValueOfTheThemeInUseAndABuiltInOneGetsACopyFirst() async throws {
        let config = try temporaryFolder()
        let app = FakeRunningApp()
        let api = api(config, app: app)

        let first = try await answer(api, ["theme", "set", "dark.ink", "#FF0000"])
        let second = try await answer(api, ["theme", "set", "look.corner", "12"])
        let wrong = try await answer(api, ["theme", "set", "look.glass", "wood"])

        XCTAssertEqual(first.output, "Made the theme Openspot copy, and set dark.ink to #FF0000.\n")
        XCTAssertEqual(second.output, "Set look.corner to 12.\n")
        XCTAssertEqual(wrong.code, 1)
        XCTAssertTrue(wrong.errors.contains("look.glass is clear or regular"), wrong.errors)
        let text = try String(contentsOf: config.appendingPathComponent("themes/Openspot copy.theme/theme.toml"), encoding: .utf8)
        let theme = Theme(text: text)
        XCTAssertEqual(theme.faults, [])
        XCTAssertEqual(theme.colours.dark.ink, ThemeColor(text: "#FF0000"))
        XCTAssertEqual(theme.choice(ThemeKey(section: "look", key: "corner")), .integer(12))
        let themes = await app.themes
        XCTAssertEqual(themes.last?.colours.dark.ink, ThemeColor(text: "#FF0000"))
    }

    func testAReloadDrawsWithTheFileOfTheThemeInUse() async throws {
        let config = try temporaryFolder()
        let app = FakeRunningApp()
        let api = api(config, app: app)
        _ = try await answer(api, ["theme", "new"])
        try "[advanced]\nbackdrop-blur = 8\n".write(to: config.appendingPathComponent("themes/Theme 2.theme/theme.toml"), atomically: true, encoding: .utf8)

        let reloaded = try await answer(api, ["theme", "reload"])

        XCTAssertEqual(reloaded, CommandAnswer())
        let themes = await app.themes
        XCTAssertEqual(themes.last?.layout.backdrop.blur, 8)
        XCTAssertEqual(themes.last?.colours.glass, .regular)
    }

    func testASetOfABuiltInThemeWritesACopyAndTheAppDrawsWithEachKey() async throws {
        let config = try temporaryFolder()
        let app = FakeRunningApp()
        let api = api(config, app: app)

        let set = try await answer(api, ["theme", "set", "dark.accent", "#FF2D92", "look.corner", "8"])
        let wrong = try await answer(api, ["theme", "set", "look.corner", "round"])

        XCTAssertEqual(set.output, "Made the theme Openspot copy, and set dark.accent to #FF2D92, look.corner to 8.\n")
        XCTAssertNotEqual(wrong.code, 0)
        let themes = await app.themes
        XCTAssertEqual(themes.last?.colours.dark.accent.text, "#FF2D92")
        XCTAssertEqual(themes.last?.layout.radius.card, 8)
    }

    func testTheListMarksEachBuiltInThemeAndPutsThemFirst() async throws {
        let config = try temporaryFolder()
        let shipped = config.appendingPathComponent("Openspot.app/Themes")
        let openspot = shipped.appendingPathComponent("openspot.theme/theme.toml")
        try FileManager.default.createDirectory(at: openspot.deletingLastPathComponent(), withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: Repo.theme, to: openspot)
        try FileManager.default.createDirectory(at: shipped.appendingPathComponent("paper.theme"), withIntermediateDirectories: true)
        try "[dark]\naccent = \"#FF9F0A\"\n".write(to: shipped.appendingPathComponent("paper.theme/theme.toml"), atomically: true, encoding: .utf8)
        let app = FakeRunningApp()
        let api = api(config, app: app, theme: openspot)
        _ = try await answer(api, ["theme", "new"])

        let list = try await answer(api, ["theme", "list"])
        let used = try await answer(api, ["theme", "use", "paper"])

        XCTAssertEqual(Self.names(list.output), "item=Openspot\nbuiltin=true\n\nitem=Paper\nbuiltin=true\n\nitem=Theme 2\nused=true\n\n")
        XCTAssertEqual(used.output, "Switched to the theme Paper.\n")
        let themes = await app.themes
        XCTAssertEqual(themes.last?.colours.dark.accent, ThemeColor(text: "#FF9F0A"))
    }

    func testANewThemeHasTheValuesOfTheBuiltInOne() async throws {
        let config = try temporaryFolder()
        let app = FakeRunningApp()
        let api = api(config, app: app)

        _ = try await answer(api, ["theme", "new"])

        let themes = await app.themes
        XCTAssertEqual(themes.last?.colours, ThemeFolder.read(builtIn: Repo.theme).colours)
    }

    func testAThemeInUseReachesTheAppWholeInOneDress() async throws {
        let config = try temporaryFolder()
        let app = FakeRunningApp()
        let api = api(config, app: app)
        _ = try await answer(api, ["theme", "new"])
        _ = try await answer(api, ["theme", "new"])
        let before = await app.looksWorn

        _ = try await answer(api, ["theme", "use", "Theme 2"])

        let looksWorn = await app.looksWorn
        XCTAssertEqual(looksWorn, before + 1)
    }

    func testTheListGivesTheBackgroundInkAndAccentOfEachThemeInDarkAndLight() async throws {
        let config = try temporaryFolder()
        let api = api(config, app: FakeRunningApp())
        _ = try await answer(api, ["theme", "new"])
        try "[dark]\nbackground = \"#282A36\"\naccent = \"#BD93F9\"\n".write(to: config.appendingPathComponent("themes/Theme 2.theme/theme.toml"), atomically: true, encoding: .utf8)

        let list = try await answer(api, ["theme", "list"])

        let blocks = TextBlock.blocks(in: list.output)
        let swatch = { (name: String) in
            ["dark.background", "dark.ink", "dark.accent", "light.background", "light.ink", "light.accent"].map { blocks.first { $0.value("item") == name }?.value($0) ?? "" }
        }
        XCTAssertEqual(swatch("Openspot"), ["#000000", "#FFFFFF", "accent", "#FFFFFF", "#1C1C1C", "accent"])
        XCTAssertEqual(swatch("Theme 2"), ["#282A36", "#FFFFFF", "#BD93F9", "#FFFFFF", "#1C1C1C", "accent"])
    }

    private static func names(_ output: String) -> String {
        output.split(separator: "\n", omittingEmptySubsequences: false).filter { !$0.hasPrefix("dark.") && !$0.hasPrefix("light.") }.joined(separator: "\n")
    }

    func testEachVerbIsOneOfTheThemeNoun() {
        let parse = { (words: [String]) in CommandLineCall(arguments: ["theme"] + words, environment: [:])?.value as? ThemeCall }

        XCTAssertEqual(parse(["reload"]), .reload)
        XCTAssertEqual(parse(["open"]), .open(nil))
        XCTAssertEqual(parse(["open", "Dusk"]), .open("Dusk"))
        XCTAssertNil(parse(["edit"]))
        XCTAssertEqual(parse(["list"]), .list(.frame))
        XCTAssertEqual(parse(["use", "Dusk"]), .use("Dusk"))
        XCTAssertEqual(parse(["new"]), .new)
        XCTAssertEqual(parse(["duplicate"]), .duplicate(nil))
        XCTAssertEqual(parse(["duplicate", "Dusk"]), .duplicate("Dusk"))
        XCTAssertEqual(parse(["rename", "Dusk", "Night"]), .rename("Dusk", "Night"))
        XCTAssertEqual(parse(["delete", "Dusk"]), .delete("Dusk"))
        XCTAssertNil(parse(["rename", "Dusk"]))
        XCTAssertEqual(parse(["set", "dark.ink", "#FFFFFF", "look.corner", "20"]), .set(["dark.ink", "#FFFFFF", "look.corner", "20"]))
        XCTAssertNil(parse(["set", "dark.ink"]))
        XCTAssertNil(CommandLineCall(arguments: ["app", "theme"], environment: [:])?.value as? AppCall)
    }
}
