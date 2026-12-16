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
    value = 'day'
    [actions.new]
    title = 'New Note…'
    changes = true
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
        try await call(words, by: id)
    }

    private func call(_ words: [String], by id: String = "notes") async throws -> CommandAnswer {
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

    func testSettingsSaysWhichActionsThePersonChanges() async throws {
        _ = try await call("action", "add", "ideas", "--title", "Ideas")

        let rows = try await keys

        XCTAssertEqual(rows.map(\.key), ["key.write", "key.today", "key.ideas"])
        XCTAssertEqual(rows.map(\.isChangeable), [false, true, true])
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
        let calls = try saysEachCall()
        await model.reload()
        await model.settingsBook.read()
        let row = try XCTUnwrap(model.settingsBook.rows.actionRows(of: "notes").first)

        model.change(action: row, of: "notes")
        try await wait("the change") { calls() == "new|today|day\n" }
        model.change(action: nil, of: "notes")
        try await wait("the add") { calls() == "new|today|day\nnew||\n" }
    }

    private func saysEachCall() throws -> () -> String {
        let calls = folder.appendingPathComponent("calls")
        try script("notes", toml: Self.notes, "in=$(cat); printf '%s|%s|%s\\n' \"$1\" \"$(printf '%s\\n' \"$in\" | \(TestSpot.input("item")))\" \"$(printf '%s\\n' \"$in\" | \(TestSpot.input("value")))\" >> '\(calls.path)'")
        return { (try? String(contentsOf: calls, encoding: .utf8)) ?? "" }
    }

    func testAPressHandsOverTheValueThatItsActionHasNow() async throws {
        let calls = try saysEachCall()
        await model.reload()
        let key = GlobalKey(spot: "notes", command: "today", shortcut: try XCTUnwrap(Shortcut(text: "option+i")))

        model.press(key)
        try await wait("the first value") { calls() == "today||day\n" }
        _ = try await call("action", "add", "today", "--value", "week")
        model.press(key)

        try await wait("the next value") { calls() == "today||day\ntoday||week\n" }
        let listed = try await call("action", "list")
        XCTAssertTrue(listed.output.contains("item=today\ntitle=Today\nicon=sun.max\nvalue=week\n"), listed.output)
    }

    func testUndoBringsBackTheValueThatAChangeFromSettingsGave() async throws {
        try await changesFromSettings("action add today --value week --icon book")
        XCTAssertEqual(actions[1], "today|Today|book")
        XCTAssertEqual(value, "week")

        model.settingsBook.undo.undo()
        try await wait("the old value") { self.value == "day" && self.actions[1] == "today|Today|sun.max" }

        try await wait("the read rows") { self.model.settingsBook.undo.canRedo }
        model.settingsBook.undo.redo()
        try await wait("the new value again") { self.value == "week" && self.actions[1] == "today|Today|book" }
    }

    func testActionsWithOneShortcutGetOnePressWithTheValueOfEachInTheirOrder() async throws {
        let calls = folder.appendingPathComponent("calls")
        try script("notes", toml: Self.notes + "\n[actions.gone]\ntitle = 'Gone'\nvalue = 'all'\nconfirm = 'Sure?'", "in=$(cat); printf '%s|%s\\n' \"$1\" \"$(printf '%s\\n' \"$in\" | \(TestSpot.input("value")) | paste -sd, -)\" >> '\(calls.path)'")
        await model.reload()
        _ = try await call("action", "add", "week", "--title", "Week", "--value", "week")
        let shortcut = try XCTUnwrap(Shortcut(text: "option+t"))
        for id in ["week", "today", "gone", "write"] { try model.files.config.change { $0.assign(.key(shortcut), to: "notes", act: .command(id)) } }
        await model.reload()
        let held = try XCTUnwrap(host.held.last)
        XCTAssertEqual(held.map(\.act), [.command("week"), .command("gone"), .command("write")])

        model.press(held[0])

        try await wait("the press") { (try? String(contentsOf: calls, encoding: .utf8)) == "today|day,week\n" }
        XCTAssertEqual(model.flashIcon, .symbol(try XCTUnwrap(model.entry("notes")).spot.symbol))
    }

    func testSettingsSaysWhichActionsTakeTurnsAndWarnsOnlyOfAClash() async throws {
        _ = try await call("action", "add", "week", "--title", "Week", "--value", "week")
        let book = model.settingsBook
        await book.read()
        let row = { (item: String) in try XCTUnwrap(book.rows.row(item)) }

        await book.set(try row("notes/key.today"), to: "option+t")
        await book.set(try row("notes/key.week"), to: "option+t")

        XCTAssertNil(book.rows.clash(of: "notes/key.today"))
        XCTAssertEqual(book.rows.keyNote(of: "notes/key.today"), "Takes turns with Week")
        XCTAssertEqual(book.clashes(of: "notes/key.week"), 0)

        await book.set(try row("other/key.go"), to: "option+t")

        XCTAssertEqual(book.rows.clash(of: "notes/key.today"), "Also runs Other · Go")
        XCTAssertEqual(book.rows.clash(of: "other/key.go"), "Also runs Notes · Today, runs Notes · Week")
    }

    func testUndoOfARenameLeavesTheConfigAsItWas() async throws {
        try model.files.config.change { $0.assign(.key(Shortcut(text: "option+t")!), to: "notes", act: .command("today")) }
        await model.reload()
        let book = model.settingsBook
        await book.read()
        let before = model.files.config.read()

        await book.rename(try XCTUnwrap(book.rows.actionRows(of: "notes").first), to: "Journal")
        XCTAssertNotEqual(model.files.config.read(), before)
        book.undo.undo()

        try await wait("the config from before") { self.model.files.config.read() == before }
    }

    func testUndoRemovesTheActionThatSettingsAdded() async throws {
        try await changesFromSettings("action add ideas --title Ideas --value idea")
        XCTAssertEqual(actions.last, "ideas|Ideas|")

        model.settingsBook.undo.undo()

        try await wait("the actions from before") { self.actions.count == 3 }
    }

    private var value: String? {
        model.runsByID["notes"]?.spot.commands.first { $0.id == "today" }?.value
    }

    private func changesFromSettings(_ words: String) async throws {
        let book = model.settingsBook
        await book.read()
        _ = try await book.change(actionsOf: "notes", named: "Change") {
            _ = try await self.call(words.split(separator: " ").map(String.init))
            return .stopped
        }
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
