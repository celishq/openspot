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

    private func spot(_ toml: String) throws -> (spot: Spot?, refused: [String]) {
        let spots = try temporaryFolder()
        try "#!/bin/sh\necho\n".writeScript(to: spots.appendingPathComponent("snooze.spot/snooze.sh"), toml: toml)
        let scan = try SpotsFolder(url: spots).scan()
        return (scan.spots.first, scan.refused.map(\.reason))
    }

    func testADryRunThatIsNotTrueOrFalseRefusesTheSpot() throws {
        let loaded = try spot("title = 'Snooze'\n\n[actions.wake]\ndry-run = 'yes'\n")

        XCTAssertNil(loaded.spot)
        XCTAssertTrue(loaded.refused.first?.contains("dry-run") == true, loaded.refused.joined())
    }

    func testActionsAndSettingsReadEachType() throws {
        let manifest = try Manifest(text: Self.toml, folder: "/spots/snooze.spot").script("snooze.sh")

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
        let manifest = try Manifest(text: "[actions.take]\ninputs.code = 'number'\n\n[events.picked]\nnote = 'text'", folder: "/spots/picker.spot").script("picker.sh")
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
        let manifest = try Manifest(text: "[settings]\nmorning = { type = \"choice\", icon = \"sunrise\", options = [\"8:00\"] }", folder: "/spots/snooze.spot").script("snooze.sh")

        XCTAssertEqual(manifest.settings.first?.icon, "sunrise")
    }

    func testASpotStaysAndOffersEachTitledActionWithItsCommands() throws {
        let spot = try XCTUnwrap(spot(Self.toml).spot)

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
            let refused = try spot(toml).refused

            XCTAssertEqual(refused.count, 1, toml)
            XCTAssertTrue(refused.first?.contains(key) == true, "\(toml): \(refused)")
        }
    }

    func testAPatternThatIsNoRegexOrIsOnATypeOtherThanUrlOrTextFailsTheLoad() throws {
        XCTAssertEqual(try spot("[actions.wake]\ninputs.url = { type = \"url\", pattern = \"(\" }").refused, [
            "Snooze cannot load: spot.toml: [actions.wake] inputs.url has a pattern that is not a regular expression: (."
        ])
        XCTAssertEqual(try spot("[actions.wake]\ninputs.count = { type = \"number\", pattern = \"^1\" }").refused, [
            "Snooze cannot load: spot.toml: [actions.wake] inputs.count has a pattern, which only a url or a text takes."
        ])
    }

    func testADropOfAUrlOrTextFailsTheLoadAndNamesAnActionAsTheWay() throws {
        XCTAssertEqual(try spot("[on]\ndrop = [\"png\", \"url\"]").refused, [
            "Snooze cannot load: spot.toml: [on] drop takes files. Take a link or text with an action that has a url or text input."
        ])
    }

    func testAValueThatDoesNotMatchThePatternOfItsInputFailsTheCheck() throws {
        let manifest = try Manifest(text: "[actions.approve]\ninputs.url = { type = \"url\", pattern = \"^https://github\\\\.com/\" }", folder: "/spots/review.spot").script("review.sh")
        let check = try XCTUnwrap(manifest.actions.first).check

        XCTAssertEqual(try check.checked([.init(key: "url", value: "https://github.com/a")]).map(\.value), ["https://github.com/a"])
        XCTAssertThrowsError(try check.checked([.init(key: "url", value: "https://example.com/a")])) { error in
            XCTAssertEqual(SpotRuns.reason(error), "approve cannot run: url takes a value that matches ^https://github\\.com/, and got https://example.com/a.")
        }
    }

    func testAnUnknownKeyLoadsAndNamesTheKeyItSkips() throws {
        let cases = [
            "[actions.wake]\ntitel = \"Wake\"": "titel",
            "[actions.wake]\ninputs.url = { type = \"url\", requird = true }": "requird",
            "[settings]\ncity = { type = \"text\", required = true }": "required",
            "[actions.wake]\nresults.url = \"url\"": "results.url"
        ]
        for (toml, key) in cases {
            let loaded = try spot(toml)

            XCTAssertEqual(loaded.refused, [], toml)
            XCTAssertTrue(loaded.spot?.unknownKeys.first?.hasSuffix(key) == true, "\(toml): \(loaded.spot?.unknownKeys ?? [])")
        }
    }

    func testEachKeyOfTheOldFormLoadsAsAnUnknownKey() throws {
        let cases = [
            "mode = \"stay\"": "mode", "on = [\"panel.open\"]": "on", "offers = [\"search\"]": "offers", "placeholder = \"Text\"": "placeholder",
            "drop = \"png\"": "drop", "emits = [\"music.track\"]": "emits", "[commands.go]\ntitle = \"Go\"": "commands",
            "[settings.city]\ntitle = \"City\"": "settings", "[scripts.other]\ntitle = \"Other\"": "scripts"
        ]
        for (toml, key) in cases {
            let loaded = try spot(toml)

            XCTAssertEqual(loaded.refused, [], toml)
            XCTAssertEqual(loaded.spot?.unknownKeys, [key], toml)
        }
    }

    func testStayFalseRunsAProcessPerCall() throws {
        XCTAssertEqual(try spot("stay = false").spot?.mode, .once)
    }
}
