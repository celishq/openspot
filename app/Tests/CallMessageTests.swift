import XCTest
@testable import OpenspotCore

@MainActor
final class CallMessageTests: SpotRunsCase {
    private func text(_ name: String) -> String {
        (try? String(contentsOfFile: path(name), encoding: .utf8)) ?? ""
    }

    private var keeps: String {
        "{ echo \"$*\"; cat; env | grep '^OPENSPOT_\\(REASON\\|VALUE\\|PAGE\\|SETTING_\\)' | sort; echo; } >> '\(path("calls"))'"
    }

    func testAShowCallCarriesItsEventOnStdinAndNotInTheEnvironment() async throws {
        try script(toml: "", keeps)
        let sheet = try sheet()

        sheet.show(need: .change)
        try await wait("the show") { self.text("calls").hasSuffix("\n\n") && !sheet.isShowing }
        sheet.answer("milk")

        try await wait("the answer") { self.text("calls").contains("search\n") && sheet.calls.isEmpty }
        XCTAssertEqual(text("calls"), "show\ninput.openspot.event=openspot.spot.change\n\nsearch\ninput.openspot.query=milk\n\n")
    }

    func testStdinHoldsTheInputsTheSettingsTheRouteAndThePickedItem() async throws {
        try script(toml: "[settings]\ncity = 'text'\ntoken = 'secret'", """
        case "$1" in
          show) printf 'frame=\\nclass=gap-inner\\n\\nfield=search\\ntitle=Find\\nvalue=\\n\\nfield=title\\nvalue=Groceries\\n\\nbox=list\\nrole=list\\n\\nitem=a\\nparent=list\\ntitle=A\\ndata.meeting=42\\n' ;;
          *) \(keeps) ;;
        esac
        """)
        let store = SecretStore(file: folder.appendingPathComponent("secrets.json"))
        try store.keep("k1", key: "token", of: "script")
        runs.secrets = store
        let sheet = try sheet()
        runs.take(settings: [KeptSetting(spot: "script", key: "city", value: "Paris")])
        runs.panelOpened()
        sheet.open {}
        try await wait("the sheet") { sheet.panel != nil && sheet.list.all.count == 1 && !sheet.isShowing }
        sheet.show(FlowSheet(spot: sheet.spot.id, route: "photo/12"))
        try await wait("the route") { !sheet.isShowing }

        sheet.pick(try XCTUnwrap(sheet.list.all.first))
        try await wait("the pick") { self.text("calls").hasSuffix("\n\n") && sheet.calls.isEmpty }
        sheet.set(try XCTUnwrap(sheet.panel?.parts.first { $0.id == "search" }), to: "milk")

        try await wait("the field") { self.text("calls").contains("input.openspot.value=milk") && sheet.calls.isEmpty }
        XCTAssertEqual(text("calls"), """
        press
        input.openspot.item=a
        input.openspot.item.data.meeting=42
        input.openspot.route=photo/12
        setting.city=Paris

        search
        input.search=milk
        input.title=Groceries
        input.openspot.value=milk
        input.openspot.route=photo/12
        setting.city=Paris


        """)
    }

    func testAStayingSpotGetsTheSameBlockAfterItsCall() async throws {
        try script(toml: "stay = true\n[settings]\ncity = 'text'", """
        while IFS= read -r line; do
          printf '%s\\n' "$line" >> '\(path("stdin"))'
          case $line in
            call=*) n=${line#call=} ;;
            '') printf 'call=%s\\n---\\ntitle=Hi\\n---\\nend=%s\\n---\\n' "$n" "$n" ;;
          esac
        done
        """)
        let sheet = try sheet()
        runs.take(settings: [KeptSetting(spot: "script", key: "city", value: "Paris")])
        runs.panelOpened()

        sheet.open {}

        try await wait("the call") { self.text("stdin").hasSuffix("\n\n") }
        let lines = text("stdin").split(separator: "\n", omittingEmptySubsequences: false)
        XCTAssertEqual(lines.filter { $0.hasPrefix("token=") }.count, 1)
        XCTAssertEqual(lines.filter { !$0.hasPrefix("token=") }.joined(separator: "\n"), "call=1\narg=show\ninput.openspot.event=openspot.sheet.open\nsetting.city=Paris\n\n")
    }
}
