import XCTest
@testable import OpenspotCore

@MainActor
final class SettingItemsTests: PanelCase {
    private static let toml = """
    title = 'Senders'
    [settings]
    city = 'text'
    senders = { type = '[item]', title = 'Senders', icon = 'paperplane' }
    [actions.senders]
    [actions.add]
    title = 'Add a Sender…'
    [actions.revoke]
    title = 'Revoke'
    [actions.notify]
    """

    private var book: SettingsBook {
        model.settingsBook
    }

    private var list: URL {
        folder.appendingPathComponent("senders")
    }

    private var calls: String {
        (try? String(contentsOf: folder.appendingPathComponent("calls"), encoding: .utf8)) ?? ""
    }

    private var names: [String] {
        book.settingItems["senders/senders"]?.items.map(\.title) ?? []
    }

    override func setUp() async throws {
        try await super.setUp()
        listen(CommandAPI(mac: Mac(), places: model.files, app: ModelApp(model: model), runs: model.runs))
        try "CI\nHome\n".write(to: list, atomically: true, encoding: .utf8)
        try script("senders", toml: Self.toml, """
        in=$(cat)
        list='\(list.path)'
        echo "$1" >> '\(folder.appendingPathComponent("calls").path)'
        case "$1" in
          senders)
            printf 'frame=\\n\\nbox=list\\nrole=list\\nnew=add\\n\\nbutton=revoke\\ntitle=Revoke\\nshortcut=cmd+backspace\\nscope=item\\nconfirm=Revoking the sender.\\n\\n'
            while read -r name; do printf 'item=%s\\nparent=list\\ntitle=%s\\ndetail=Sends alerts\\nicon=paperplane\\ndata.name=%s\\n\\nfield=notify\\nparent=%s\\ntype=bool\\ntitle=Notify\\nvalue=%s\\n\\n' "$name" "$name" "$name" "$name" "$([ -f "$list.$name" ] && echo true || echo false)"; done < "$list" ;;
          add) echo New >> "$list" ;;
          revoke) id=$(printf '%s\\n' "$in" | \(TestSpot.input("item"))); grep -vx "$id" "$list" > "$list.next"; mv "$list.next" "$list" ;;
          notify) id=$(printf '%s\\n' "$in" | \(TestSpot.input("item.data.name"))); touch "$list.$id" ;;
        esac
        """)
        await model.reload()
        model.openSettings(at: .page(.spotOf("senders")))
        try await wait("the senders") { self.names == ["CI", "Home"] }
    }

    private func row() throws -> SettingRow {
        try XCTUnwrap(book.rows.row("senders/senders"))
    }

    private func item(_ title: String) throws -> SpotItem {
        try XCTUnwrap(book.settingItems["senders/senders"]?.items.first { $0.title == title })
    }

    func testTheSpotPageListsTheItemsThatTheActionOfTheSettingPrints() async throws {
        try await wait("the rows") { self.book.rows.row("senders/senders") != nil }

        XCTAssertEqual(book.rows.ownRows(of: "senders").map(\.key), ["city", "senders"])
        XCTAssertEqual(try row().kind, .items)
        XCTAssertEqual(try item("CI").subtitle, "Sends alerts")
        XCTAssertEqual(try item("CI").picture, .symbol("paperplane"))
        XCTAssertEqual(book.settingItems["senders/senders"]?.new?.title, "Add a Sender…")
        XCTAssertEqual(book.settingItems["senders/senders"]?.remove?.id, "revoke")
    }

    func testAddRunsTheActionThatTheListNamesAndTheRowsReadAgain() async throws {
        try await wait("the rows") { self.book.rows.row("senders/senders") != nil }

        model.addItem(to: try row())

        try await wait("the new sender") { self.names == ["CI", "Home", "New"] }
        XCTAssertTrue(calls.contains("add\n"), calls)
    }

    func testRemoveRunsItsActionWithTheItemOnlyOnceItsToastLeaves() async throws {
        try await wait("the rows") { self.book.rows.row("senders/senders") != nil }

        model.remove(try item("CI"), from: try row())

        let toast = try XCTUnwrap(model.toasts.queue.first { $0.note.fix == .wait })
        XCTAssertEqual(toast.note.words, "Revoking the sender.")
        XCTAssertFalse(calls.contains("revoke"), calls)
        model.toasts.dismiss(toast.id)
        try await wait("the sender is gone") { self.names == ["Home"] }
    }

    func testASwitchOfARowRunsItsActionWithTheItem() async throws {
        try await wait("the rows") { self.book.rows.row("senders/senders") != nil }
        XCTAssertEqual(try item("Home").isOn, false)

        model.flip(try item("Home"), of: try row())

        try await wait("the switch is on") { (try? self.item("Home").isOn) == true }
    }

    func testTheRowsReadAgainWhenTheSpotSaysItsDataChanged() async throws {
        try "CI\nHome\nLate\n".write(to: list, atomically: true, encoding: .utf8)
        let spot = try XCTUnwrap(model.runsByID["senders"]?.spot)

        try SpotEnv(spot: spot, cache: model.runs.cache, runs: model.runs, clock: model.runs.clock).keep("changed", as: "senders")

        try await wait("the late sender") { self.names == ["CI", "Home", "Late"] }
    }

    func testOnlyASettingTakesAListOfItems() {
        let fault = { (text: String) in Manifest(text: text, folder: "probe.spot").fault }

        XCTAssertNotNil(fault("[actions.go]\ninputs.who = '[item]'"))
        XCTAssertNotNil(fault("[settings]\nwho = 'item'"))
        XCTAssertNil(fault("[settings]\nwho = '[item]'"))
    }
}
