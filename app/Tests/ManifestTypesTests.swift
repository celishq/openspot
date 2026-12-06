import XCTest
@testable import OpenspotCore

final class ManifestTypesTests: XCTestCase {
    private static let toml = """
    title = "Snooze Tab"
    stay = true

    [settings]
    browser = { type = "choice", options = ["Safari", "Chrome"], default = "Safari", title = "Browser", description = "Where tabs open" }
    token = "secret"
    limit = "number"

    [actions.snooze]
    title = "Snooze Tab"
    icon = "moon"
    confirm = "Snooze again"
    inputs.url = { type = "url", required = true, description = "The tab to snooze" }
    inputs.text = "text"
    inputs.count = "number"
    inputs.loud = "bool"
    inputs.at = "date"
    inputs.wait = "duration"
    inputs.file = "file"
    inputs.key = "secret"
    inputs.tags = "[text]"
    inputs.size = { type = "choice", options = ["s", "m"], default = "m" }
    outputs.until = "date"

    [actions.wake]
    inputs.url = "url"
    dry-run = true

    [actions.go]
    title = "Go"
    """

    func testADryRunThatIsNotTrueOrFalseRefusesTheSpot() throws {
        let loaded = try self.loaded(toml: "title = 'Snooze'\n\n[actions.wake]\ndry-run = 'yes'\n")

        XCTAssertNil(loaded.spot)
        XCTAssertTrue(loaded.refused.first?.contains("dry-run") == true, loaded.refused.joined())
    }

    func testActionsAndSettingsReadEachType() throws {
        let manifest = try Manifest.test(Self.toml, main: "snooze.sh")

        let snooze = try XCTUnwrap(manifest.actions.first)
        XCTAssertEqual(manifest.actions.map(\.id), ["snooze", "wake", "go"])
        XCTAssertEqual(snooze.title, "Snooze Tab")
        XCTAssertEqual(snooze.icon, "moon")
        XCTAssertEqual(snooze.confirm, "Snooze again")
        XCTAssertEqual(manifest.actions.map(\.dryRun), [false, true, false])
        XCTAssertEqual(snooze.inputs.map(\.name), ["url", "text", "count", "loud", "at", "wait", "file", "key", "tags", "size"])
        XCTAssertEqual(snooze.inputs.map(\.type.name), ["url", "text", "number", "bool", "date", "duration", "file", "secret", "[text]", "choice"])
        XCTAssertEqual(snooze.inputs.first?.isRequired, true)
        XCTAssertEqual(snooze.inputs.first?.detail, "The tab to snooze")
        XCTAssertEqual(snooze.inputs.last?.options, ["s", "m"])
        XCTAssertEqual(snooze.inputs.last?.defaultValue, "m")
        XCTAssertEqual(snooze.outputs.map(\.name), ["until"])
        XCTAssertEqual(manifest.stay, true)
        XCTAssertEqual(manifest.settings.map(\.id), ["browser", "token", "limit"])
        XCTAssertEqual(manifest.settings.first?.title, "Browser")
        XCTAssertEqual(manifest.settings.first?.options, ["Safari", "Chrome"])
        XCTAssertEqual(manifest.settings.first?.defaultValue, "Safari")
        XCTAssertEqual(manifest.settings.map(\.isSecret), [false, true, false])
    }

    func testAnActionRefusesAnInputItDoesNotDeclareAsAnEventRefusesAValue() throws {
        let manifest = try Manifest.test("[actions.take]\ninputs.code = 'number'\n\n[events.picked]\nnote = 'text'", main: "picker.sh")
        let given = [TextBlock.Field(key: "colour", value: "red")]

        let reasons = [try XCTUnwrap(manifest.actions.first).check, try XCTUnwrap(manifest.events.first).check].map { check in
            do {
                return "passed with \(try check.checked(given))"
            } catch {
                return SpotRuns.reason(error)
            }
        }

        XCTAssertEqual(reasons, ["take has no input colour. Its inputs are: code.", "picked has no value colour. Its values are: note."])
    }

    func testATypedSettingTakesAnIcon() throws {
        let manifest = try Manifest.test("[settings]\nmorning = { type = \"choice\", icon = \"sunrise\", options = [\"8:00\"] }", main: "snooze.sh")

        XCTAssertEqual(manifest.settings.first?.icon, "sunrise")
    }

    func testASpotStaysAndOffersEachTitledActionWithItsCommands() throws {
        let spot = try XCTUnwrap(loaded(toml: Self.toml).spot)

        XCTAssertEqual(spot.mode, .stay)
        XCTAssertEqual(spot.actions.map(\.id), ["snooze", "wake", "go"])
        XCTAssertEqual(spot.commands.map(\.id), ["snooze", "go"])
        XCTAssertEqual(spot.commands.first?.title, "Snooze Tab")
    }

    func testAWrongTypeFailsTheLoadWithALineThatNamesTheKey() throws {
        let cases = [
            "[actions.wake]\ninputs.url = \"link\"": "inputs.url",
            "[actions.wake]\noutputs.at = { type = \"when\" }": "outputs.at",
            "[settings]\ncity = \"place\"": "city",
            "[settings]\ncity = 3": "city",
            "[actions.wake]\ninputs.url = { type = \"url\", required = \"yes\" }": "required",
            "[actions.wake]\ninputs.size = { type = \"choice\" }": "options",
            "[actions.wake]\ninputs.count = { type = \"number\", default = \"many\" }": "default",
            "stay = \"yes\"": "stay"
        ]
        for (toml, key) in cases {
            let refused = try loaded(toml: toml).refused

            XCTAssertEqual(refused.count, 1, toml)
            XCTAssertTrue(refused.first?.contains(key) == true, "\(toml): \(refused)")
        }
    }

    func testAPatternThatIsNoRegexOrIsOnATypeOtherThanUrlOrTextFailsTheLoad() throws {
        XCTAssertEqual(try loaded(toml: "[actions.wake]\ninputs.url = { type = \"url\", pattern = \"(\" }").refused, [
            "Snooze cannot load: spot.toml: [actions.wake] inputs.url has a pattern that is not a regular expression: (."
        ])
        XCTAssertEqual(try loaded(toml: "[actions.wake]\ninputs.count = { type = \"number\", pattern = \"^1\" }").refused, [
            "Snooze cannot load: spot.toml: [actions.wake] inputs.count has a pattern, which only a url or a text takes."
        ])
    }

    func testAValueThatDoesNotMatchThePatternOfItsInputFailsTheCheck() throws {
        let manifest = try Manifest.test("[actions.approve]\ninputs.url = { type = \"url\", pattern = \"^https://github\\\\.com/\" }", main: "review.sh")
        let check = try XCTUnwrap(manifest.actions.first).check

        XCTAssertEqual(try check.checked([.init(key: "url", value: "https://github.com/a")]).map(\.value), ["https://github.com/a"])
        XCTAssertThrowsError(try check.checked([.init(key: "url", value: "https://example.com/a")])) { error in
            XCTAssertEqual(SpotRuns.reason(error), "approve cannot run: url takes a value that matches ^https://github\\.com/, and got https://example.com/a.")
        }
    }

    func testEachUnknownKeyLoadsTheSpotAndIsNamedOnce() throws {
        let cases: [(toml: String, keys: [String])] = [
            ("titel = \"Cups\"", ["titel"]),
            ("title = 'T'\nTitle = 'U'", ["Title"]),
            ("title = 'T'\n[look]\ncolour = 'red'", ["look"]),
            ("title = 'Coffee'\n# Set CITY=Paris to change it", []),
            ("[actions.wake]\ntitel = \"Wake\"", ["[actions.wake] titel"]),
            ("[actions.wake]\ninputs.url = { type = \"url\", requird = true }", ["[actions.wake] inputs.url requird"]),
            ("[actions.wake]\nresults.url = \"url\"", ["[actions.wake] results.url"]),
            ("[actions.go]\ntitle = 'Go'\ncolour = 'red'", ["[actions.go] colour"]),
            ("[actions.go]\ntitle = 'Go'\nshortcut = 'cmd+return'", ["[actions.go] shortcut"]),
            ("[settings]\ncity = { type = \"text\", required = true }", ["[settings] city required"]),
            ("[settings]\nlook = { type = 'text', titel = 'Look' }", ["[settings] look titel"]),
            ("[on]\nsunrise = true", ["[on] sunrise"]),
            ("[on]\n\"openspot.power.chnage\" = true\nlater = true", ["[on] openspot.power.chnage", "[on] later"]),
            ("[on]\nattach = '^com\\.apple\\.Safari$'", ["[on] attach"]),
            ("answers = \"card\"\n\n[on]\nsearch = true", ["answers"]),
            ("[uses]\nscreen = 'Takes the picture you send.'\n\n[descriptions]\nscreen = 'Old words.'", ["descriptions"]),
            ("view = 'cups.swift'", ["view"]),
            ("window = 'settings'", ["window"]),
            ("mode = \"stay\"", ["mode"]),
            ("mode = \"always\"", ["mode"]),
            ("on = [\"openspot.panel.open\"]", ["on"]),
            ("offers = [\"search\"]", ["offers"]),
            ("offers = ['card']", ["offers"]),
            ("offers = ['menubar']", ["offers"]),
            ("offers = ['float']", ["offers"]),
            ("offers = ['window']", ["offers"]),
            ("offers = ['none']", ["offers"]),
            ("places = ['card', 'search']", []),
            ("placeholder = \"Text\"", ["placeholder"]),
            ("drop = \"png\"", ["drop"]),
            ("drop = \"png\"\n\n[on]\nevery = 60", ["drop"]),
            ("emits = [\"music.track\"]", ["emits"]),
            ("[commands.go]\ntitle = \"Go\"", ["commands"]),
            ("[settings.city]\ntitle = \"City\"", ["settings"]),
            ("[scripts.other]\ntitle = \"Other\"", ["scripts"])
        ]
        for (toml, keys) in cases {
            let loaded = try self.loaded(toml: toml)

            XCTAssertEqual(loaded.refused, [], toml)
            XCTAssertEqual(loaded.spot?.unknownKeys, keys, toml)
        }
    }

    func testStayFalseRunsAProcessPerCall() throws {
        XCTAssertEqual(try loaded(toml: "stay = false").spot?.mode, .once)
    }
}
