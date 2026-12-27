import XCTest
@testable import OpenspotCore

final class ManifestSchemaTests: XCTestCase {
    private var root: URL!

    private var environment: [String: String] {
        ["OPENSPOT_CONFIG": root.path, "OPENSPOT_SPOTS": root.appendingPathComponent("spots").path, "OPENSPOT_CORE": root.appendingPathComponent("core").path]
    }

    override func setUpWithError() throws {
        root = try temporaryFolder()
    }

    private func answer(_ arguments: [String]) async throws -> CommandAnswer {
        let call = try XCTUnwrap(CommandLineCall(arguments: arguments, environment: environment))
        let work = try XCTUnwrap(CommandAPI(mac: Mac(guide: root.appendingPathComponent("DOCS.md")), places: .test(environment), app: FakeRunningApp()).work(for: call, request: .test(arguments, in: environment)))
        return await work()
    }

    func testTheRepoCopyOfTheSchemaIsTheOneThatOpenspotSchemaPrints() async throws {
        let copy = try String(contentsOf: Repo.root.appendingPathComponent(ManifestSchema.repoPath), encoding: .utf8)

        let printed = try await answer(["schema"])

        XCTAssertEqual(printed.code, 0, printed.errors)
        XCTAssertEqual(printed.output, ManifestSchema.text)
        XCTAssertEqual(copy, ManifestSchema.text, "Run `openspot schema > \(ManifestSchema.repoPath)` with a Debug build")
    }

    func testTheRepoCopyOfTheWordsIsTheOneThatOpenspotSchemaWordsPrints() async throws {
        let printed = try await answer(["schema", "words"])

        XCTAssertEqual(printed.code, 0, printed.errors)
        XCTAssertEqual(printed.output, SpotWords.text)
        let copy = try String(contentsOf: Repo.root.appendingPathComponent(SpotWords.repoPath), encoding: .utf8)
        XCTAssertTrue(copy == SpotWords.text, """
        \(SpotWords.repoPath) is out of date. Write it again from the root of the repo:
        make build && ".temp/dd/Build/Products/Debug/Openspot Nightly.app/Contents/Helpers/openspot" schema words > \(SpotWords.repoPath)
        """)
    }

    func testTheSchemaNamesEachKeyThatTheParserTakes() throws {
        let schema = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(ManifestSchema.text.utf8)) as? [String: Any])
        let properties = try XCTUnwrap(schema["properties"] as? [String: Any])

        XCTAssertEqual(Set(properties.keys), Manifest.keys.union(Manifest.tables).union(["scripts"]))
        XCTAssertEqual(schema["additionalProperties"] as? Bool, false)
    }

    func testTheSchemaTakesEachSpotFileOfTheRepo() throws {
        let schema = try SchemaRead(ManifestSchema.text)
        let files = try ["core", "store", "examples", "admin"].flatMap { folder in
            let url = Repo.root.appendingPathComponent(folder)
            return try FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: nil).filter { $0.pathExtension == "spot" }
        }.map { $0.appendingPathComponent(Manifest.fileName) }

        XCTAssertGreaterThan(files.count, 40)
        for file in files {
            XCTAssertEqual(try schema.faults(in: String(contentsOf: file, encoding: .utf8)), [], file.path)
        }
    }

    func testTheSchemaTakesATableThatTheParserTakesAndRefusesOneThatItRefuses() throws {
        let schema = try SchemaRead(ManifestSchema.text)
        let account = String(repeating: "a", count: 64)
        let cases = [
            ("[uses]\nnetwork = \"Reads your usage.\"", true),
            ("[uses]\nnetwork = { \"a.com\" = \"Reads.\" }", true),
            ("[uses.network]\n\"a.com\" = \"Reads.\"\n\"b.com\" = { why = \"Reads.\", authorize = true }", true),
            ("[uses.network]\n\"a.com\" = { why = \"Reads.\", sign = true }", false),
            ("[uses.network]\n\"a.com\" = { why = \"Reads.\", authorize = \"yes\" }", false),
            ("[uses.browser]\n\"a.com\" = \"Opens.\"", true),
            ("[uses.browser]\n\"a.com\" = { why = \"Opens.\" }", false),
            ("[uses.spots]\nclipboard = \"Opens your clipboard.\"", true),
            ("[uses.app]\n\"panel press\" = \"Presses the card.\"", true),
            ("[uses]\nclipboard = { a = \"b\" }", false),
            ("[authorize]\n\"a.com\" = \"Reads.\"", false),
            ("[authors]\nalice = \"\(account)\"", true),
            ("[authors]\nalice = \"short\"", false),
            ("[on]\n\"openspot.system.load\" = true\nskip-while-hidden = [\"openspot.system.load\"]", true),
            ("[on]\n\"openspot.system.load\" = true\nskip-while-hidden = true", false),
            ("[on]\n\"openspot.calendar.change\" = { days = 30 }", true),
            ("[on]\n\"openspot.calendar.change\" = { weeks = 3 }", false),
            ("[on]\n\"openspot.power.change\" = \"ac\"", true),
            ("[on]\n\"openspot.power.change\" = { days = 3 }", false),
            ("[on]\n\"openspot.screen.wake\" = \"a\"", false),
            ("[on]\n\"openspot.cache.rates\" = \"1d\"", true),
            ("[on]\n\"openspot.cache.rates\" = true", false),
            ("[on]\n\"picker.done\" = true", true),
            ("[on]\n\"openspot.cache.rates\" = \"banana\"", false),
            ("[on]\nevery = 0", false),
            ("[actions.a]\nuses = { paste = \"Types.\" }", true),
            ("[actions.a]\nuses.network = \"Reads.\"", true),
            ("[actions.a]\nuses.network = { \"a.com\" = \"Reads.\" }", false),
            ("[actions.a]\ntimeout = \"10m\"", true),
            ("[actions.a]\ntimeout = \"soon\"", false),
            ("[actions.a]\ntakes = \"image\"\ninputs.f = \"[file]\"", true),
            ("[actions.a]\ntakes = []", false),
            ("[actions.a]\ninputs.f = \"[item]\"", false),
            ("[actions.a]\ninputs.f = \"channel\"", false),
            ("[actions.a]\ninputs.f = \"pipe\"", true),
            ("[actions.a]\ninputs.f = \"[pipe]\"", false),
            ("[actions.a]\ninputs.f = \"choice\"", false),
            ("[actions.a]\ninputs.f = { type = \"choice\" }", false),
            ("[actions.a]\ninputs.f = { type = \"choice\", options = [\"a\"] }", true),
            ("[actions.a]\ninputs.f = { required = true }", false),
            ("[events.done]\nx = \"text\"", true),
            ("[events.done]\nx = \"pipe\"", false),
            ("[settings]\nzone = { title = \"Zone\" }", false),
            ("[settings]\nzone = { type = \"text\", title = \"Zone\" }", true),
            ("[settings]\nzone = { type = \"choice\", options = [\"a\"], pictures = \"looks\" }", true),
            ("[settings]\nzone = { type = \"[choice]\", options = [\"a\"], pictures = \"looks\" }", false),
            ("[settings]\nzone = { type = \"text\", pictures = \"looks\" }", false),
            ("[settings]\nzone = { type = \"[file]\", writes = false }", true),
            ("[settings]\nzone = { type = \"[file]\", writes = \"no\" }", false),
            ("[settings]\nzone = \"pipe\"", false),
            ("[settings]\nzone = \"[attachment]\"", false),
            ("[settings]\nzone = \"channel\"", false),
            ("[settings]\nzone = \"[channel]\"", true),
            ("[settings]\nzone = \"[item]\"", true),
            ("[settings]\nfloat = { default = \"option+cmd+v\" }", true),
            ("[settings]\nfloat = \"text\"", false),
            ("files = \"~/Library/Caches\"", true),
            ("files = [\"/tmp\"]", true),
            ("files = [\"Library\"]", false)
        ]
        for (toml, isTaken) in cases {
            XCTAssertEqual(Manifest(text: toml, folder: "a").fault == nil, isTaken, "the parser: \(toml)")
            XCTAssertEqual(try schema.faults(in: toml).isEmpty, isTaken, "the schema: \(toml)")
        }
    }

    func testTheSchemaTakesEachTypeWhereTheParserTakesIt() throws {
        let schema = try SchemaRead(ManifestSchema.text)
        for name in ValueType.Kind.allCases.flatMap({ [$0.rawValue, "[\($0.rawValue)]"] }) + ["hotkey"] {
            for place in ["[settings]\nx", "[actions.a]\ninputs.x", "[actions.a]\noutputs.x", "[events.a]\nx"] {
                for value in ["\"\(name)\"", "{ type = \"\(name)\" }", "{ type = \"\(name)\", options = [\"a\"] }"] {
                    let toml = "\(place) = \(value)"
                    XCTAssertEqual(try schema.faults(in: toml).isEmpty, Manifest(text: toml, folder: "a").fault == nil, toml)
                }
            }
        }
    }

    func testEachNounCommandDeclaresItsInputsFromItsUsage() throws {
        let timer = try XCTUnwrap(CommandNoun.all.first { $0.name == "timer" }?.verbs.first { $0.words == ["add"] })
        let stats = try XCTUnwrap(CommandNoun.all.first { $0.name == "spot" }?.verbs.first { $0.words == ["stats"] })

        let inputs = CommandSlot.schema(of: timer.slots)
        XCTAssertEqual(inputs["required"] as? [String], ["time", "action"])
        XCTAssertEqual(Set((inputs["properties"] as? [String: Any])?.keys ?? [:].keys), ["id", "time", "action", "input"])
        let options = try XCTUnwrap(CommandSlot.schema(of: stats.slots)["properties"] as? [String: [String: Any]])
        XCTAssertEqual(options["days"]?["type"] as? String, "string")
        XCTAssertEqual(options["json"]?["type"] as? String, "boolean")
        XCTAssertEqual(options["openmetrics"]?["type"] as? String, "boolean")
    }

    func testSpotActionsListsEachDeclaredActionInItsOrderAndEachCommandOfItsUses() async throws {
        try "#!/bin/sh\n".writeScript(to: root.appendingPathComponent("spots").spotFile("snooze"), toml: """
                [actions.snooze]
        title = "Snooze Tab"
        inputs.url = { type = "url", required = true }
        outputs.until = "date"

        [actions.clear]
        inputs.all = "bool"
        """)
        try "#!/bin/sh\n".writeScript(to: root.appendingPathComponent("spots").spotFile("plain"), toml: "[actions.go]\ntitle = 'Go'")

        try "# Keep\n\n<details>\n<summary><code>timer add</code> — Runs an action at a time.</summary>\n\n## timer add\n\n</details>\n"
            .write(to: root.appendingPathComponent("DOCS.md"), atomically: true, encoding: .utf8)

        let listed = try await answer(["spot", "actions", "snooze"])
        let plain = try await answer(["spot", "actions", "plain"])

        XCTAssertEqual(listed.code, 0, listed.errors)
        let spots = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(listed.output.utf8)) as? [[String: Any]])
        XCTAssertEqual(spots.count, 1)
        let spot = try XCTUnwrap(spots.first)
        XCTAssertEqual(spot["spot"] as? String, "snooze")
        let actions = try XCTUnwrap(spot["actions"] as? [[String: Any]])
        XCTAssertEqual(actions.map { $0["name"] as? String }, ["snooze", "clear"])
        XCTAssertEqual(actions.map { $0["title"] as? String }, ["Snooze Tab", nil])
        let snooze = try XCTUnwrap(actions.first)
        let inputs = try XCTUnwrap(snooze["inputs"] as? [String: Any])
        XCTAssertEqual(inputs["type"] as? String, "object")
        XCTAssertEqual(inputs["required"] as? [String], ["url"])
        let url = try XCTUnwrap((inputs["properties"] as? [String: Any])?["url"] as? [String: Any])
        XCTAssertEqual(url["format"] as? String, "uri")
        XCTAssertEqual(url["type"] as? String, "string")
        let outputs = try XCTUnwrap(snooze["outputs"] as? [String: Any])
        XCTAssertEqual(outputs["required"] as? [String], [])
        let until = try XCTUnwrap((outputs["properties"] as? [String: Any])?["until"] as? [String: Any])
        XCTAssertEqual(until["type"] as? String, "string")
        XCTAssertEqual(until["pattern"] as? String, "^[0-9]{4}-[0-9]{2}-[0-9]{2}")
        let clear = try XCTUnwrap(actions.last?["inputs"] as? [String: Any])
        XCTAssertEqual(clear["required"] as? [String], [])
        XCTAssertEqual(((clear["properties"] as? [String: Any])?["all"] as? [String: Any])?["type"] as? String, "boolean")
        XCTAssertEqual(((actions.last?["outputs"] as? [String: Any])?["properties"] as? [String: Any])?.count, 0)
        let commands = try XCTUnwrap(spot["commands"] as? [[String: Any]])
        XCTAssertEqual(commands.first { $0["name"] as? String == "timer add" }?["description"] as? String, "Runs an action at a time.", "\(commands.map { $0["name"] ?? "" })")
        XCTAssertFalse(commands.contains { ($0["name"] as? String)?.hasPrefix("calendar") == true })
        let bare = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(plain.output.utf8)) as? [[String: Any]])
        XCTAssertEqual((bare.first?["commands"] as? [Any])?.count, commands.count)
    }

    func testSpotActionsFailsForASpotThatDoesNotLoad() async throws {
        let answer = try await answer(["spot", "actions", "none"])

        XCTAssertEqual(answer.code, 1)
    }
}
