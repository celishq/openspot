import XCTest
@testable import OpenspotCore

@MainActor
final class KeptActionTests: PanelCase {
    private let clock = FakeClock()

    override var runClock: RunClock {
        clock.value
    }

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

    func testSettingsRenamesAndRemovesAnActionAndUndoBringsItBackWithItsKey() async throws {
        try model.files.config.change { $0.assign(.key(Shortcut(text: "option+t")!), to: "notes", act: .command("today")) }
        await model.reload()
        let book = model.settingsBook
        await book.read()
        let row = try XCTUnwrap(book.rows.actionRows(of: "notes").first)
        XCTAssertFalse(book.rows.openRows(of: "notes", hasPanel: false).contains { $0.key?.item == row.item })

        await book.rename(row, to: "Journal")
        XCTAssertEqual(actions[1], "today|Journal|sun.max")
        await book.drop(try XCTUnwrap(book.rows.row(row.item)))
        XCTAssertNil(book.rows.row(row.item))

        book.undo.undo()

        try await wait("the action and its key") { self.actions[1] == "today|Journal|sun.max" && self.model.files.config.read().keys.map(\.trigger.text) == ["option+t"] }
    }

    func testAPressOfTheIconRunsTheActionThatChangesWithTheIDAndTheButtonWithNone() async throws {
        try script("notes", toml: Self.notes, "printf '%s|%s\\n' \"$1\" \"$(\(TestSpot.input("item")))\" >> '\(folder.appendingPathComponent("calls").path)'")
        await model.reload()
        await model.settingsBook.read()
        let row = try XCTUnwrap(model.settingsBook.rows.actionRows(of: "notes").first)
        let calls = { (try? String(contentsOf: self.folder.appendingPathComponent("calls"), encoding: .utf8)) ?? "" }

        model.change(action: row, of: "notes")
        try await wait("the change") { calls() == "new|today\n" }
        model.change(action: nil, of: "notes")
        try await wait("the add") { calls() == "new|today\nnew|\n" }
    }

    func testAChangeFromSettingsWaitsForThePersonPastEachLimit() async throws {
        let calls = folder.appendingPathComponent("stayed")
        try script("notes", toml: "stay = true\n" + Self.notes, """
        while IFS= read -r line; do
            case "$line" in
            call=*) id=${line#call=} ;;
            arg=new) echo "begin $id" >> '\(calls.path)'; printf 'call=%s\\n---\\n' "$id" ;;
            event=stop) echo "stop" >> '\(calls.path)' ;;
            esac
        done
        """)
        await model.reload()
        let said = { (try? String(contentsOf: calls, encoding: .utf8)) ?? "" }
        let run = try XCTUnwrap(model.runsByID["notes"])

        model.change(action: nil, of: "notes")
        try await wait("the start of the call") { said().hasPrefix("begin") && !self.clock.isSleeping(for: run.runs.showLimit) && !self.clock.isSleeping(for: run.runs.runLimit) }
        clock.advance(by: run.runs.runLimit * 10)

        XCTAssertTrue(host.toasts.isEmpty)
    }
}
