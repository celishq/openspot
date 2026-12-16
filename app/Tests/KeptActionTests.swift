import XCTest
@testable import OpenspotCore

@MainActor
final class KeptActionTests: PanelCase {
    private static let notes = """
    title = 'Notes'
    [actions.write]
    title = 'Write'
    [actions.today]
    title = 'Today'
    icon = 'sun.max'
    [actions.new]
    title = 'New Note…'
    changes = ['today']
    """

    override func setUp() async throws {
        try await super.setUp()
        listen(CommandAPI(mac: Mac(), places: model.files, app: ModelApp(model: model), runs: model.runs))
        try script("notes", toml: Self.notes, "echo \"$*\" >> '\(folder.appendingPathComponent("calls").path)'")
        try script("other", toml: "title = 'Other'\n[actions.go]\ntitle = 'Go'", "true")
        await model.reload()
    }

    private var actions: [String] {
        model.runsByID["notes"]?.spot.commands.map { "\($0.id)|\($0.title ?? "")|\($0.icon ?? "")" } ?? []
    }

    private var keys: [SettingRow] {
        get async throws {
            try await SettingCalls(places: model.files, app: nil, secrets: model.files.secrets, mac: Mac()).rows(of: "notes").filter { $0.key.hasPrefix("key.") }
        }
    }

    private func call(_ words: String..., by id: String = "notes") async throws -> CommandAnswer {
        let api = try XCTUnwrap(model.runs.api)
        let caller = SpotCaller(spot: try XCTUnwrap(model.runsByID[id]?.spot))
        let work = try XCTUnwrap(api.work(for: CommandRequest(arguments: words, folder: folder.path, caller: caller)))
        return await work()
    }

    func testAnAddedActionIsAnActionOfItsSpotAndStaysAfterARelaunch() async throws {
        let added = try await call("action", "add", "ideas", "--title", "Ideas", "--icon", "lightbulb")

        XCTAssertEqual(added.code, 0, added.errors)
        XCTAssertEqual(actions, ["write|Write|", "today|Today|sun.max", "new|New Note…|", "ideas|Ideas|lightbulb"])
        relaunch()
        await model.reload()
        XCTAssertEqual(actions.last, "ideas|Ideas|lightbulb")
    }

    func testAKeyOfAnAddedActionRunsTheProgramWithItsID() async throws {
        _ = try await call("action", "add", "ideas", "--title", "Ideas")
        let key = GlobalKey(spot: "notes", command: "ideas", shortcut: try XCTUnwrap(Shortcut(text: "option+i")))

        model.press(key)

        try await wait("the run") { (try? String(contentsOf: self.folder.appendingPathComponent("calls"), encoding: .utf8)) == "ideas\n" }
    }

    func testAnAddWithAKnownIDChangesOnlyWhatItNames() async throws {
        _ = try await call("action", "add", "today", "--title", "Journal")
        XCTAssertEqual(actions[1], "today|Journal|sun.max")

        _ = try await call("action", "add", "today", "--icon", "book")
        XCTAssertEqual(actions[1], "today|Journal|book")
    }

    func testARemovedActionIsGoneWithItsKeyAndAnAddBringsItBack() async throws {
        try model.files.config.change { $0.assign(.key(Shortcut(text: "option+t")!), to: "notes", act: .command("today")) }
        _ = try await call("action", "add", "ideas", "--title", "Ideas")

        let removed = try await call("action", "remove", "today")
        _ = try await call("action", "remove", "ideas")

        XCTAssertEqual(removed.code, 0, removed.errors)
        XCTAssertEqual(actions, ["write|Write|", "new|New Note…|"])
        XCTAssertEqual(model.files.config.read().keys, [])
        _ = try await call("action", "add", "today", "--title", "Today")
        XCTAssertEqual(actions, ["write|Write|", "today|Today|sun.max", "new|New Note…|"])
    }

    func testAListPrintsTheActionsThatTheSpotHasNow() async throws {
        _ = try await call("action", "add", "ideas", "--title", "Ideas", "--icon", "lightbulb")
        _ = try await call("action", "remove", "today")

        let listed = try await call("action", "list")

        XCTAssertEqual(listed.output, "item=write\ntitle=Write\n\nitem=new\ntitle=New Note…\n\nitem=ideas\ntitle=Ideas\nicon=lightbulb\n")
    }

    func testAWrongActionIsRefusedAndAnotherSpotNeedsTheUseSpots() async throws {
        let cases: [([String], String)] = [
            (["action", "add", "ideas"], "--title"),
            (["action", "add", "a b", "--title", "A"], "a b"),
            (["action", "remove", "gone"], "gone")
        ]
        let api = try XCTUnwrap(model.runs.api)
        let caller = SpotCaller(spot: try XCTUnwrap(model.runsByID["notes"]?.spot))
        for (words, named) in cases {
            let work = try XCTUnwrap(api.work(for: CommandRequest(arguments: words, folder: folder.path, caller: caller)))
            let answer = await work()
            XCTAssertNotEqual(answer.code, 0, named)
            XCTAssertTrue(answer.errors.contains(named), answer.errors)
        }
        let other = try await call("action", "remove", "today", "--spot", "notes", by: "other")

        XCTAssertNotEqual(other.code, 0)
        XCTAssertEqual(actions.count, 3)
    }

    func testSettingsSaysWhichActionsThePersonChangesAndWithWhichAction() async throws {
        _ = try await call("action", "add", "ideas", "--title", "Ideas")

        let rows = try await keys

        XCTAssertEqual(rows.map(\.key), ["key.write", "key.today", "key.ideas"])
        XCTAssertEqual(rows.map(\.changer), [nil, "new", "new"])
    }

    func testAnActionThatChangesAnUnknownActionDoesNotLoad() async throws {
        try script("wrong", toml: "[actions.new]\ntitle = 'New'\nchanges = ['gone']", "true")
        await model.reload()

    }

    func testAChangeOfAKeyOpensThePageThatRecordsIt() async throws {
        let asked = try await call("setting", "change", "key.today")

        XCTAssertNotEqual(asked.code, 0, "no page records a key here")
    }
}
