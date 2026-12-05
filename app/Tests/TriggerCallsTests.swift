import XCTest
@testable import OpenspotCore

@MainActor
final class TriggerCallsTests: SpotRunsCase {
    private var client: String {
        Bundle(for: FakeHost.self).bundleURL.deletingLastPathComponent().appendingPathComponent("openspot").path
    }

    private func spot(_ on: String, toml: String = "", view: String = "show|every|search|openspot.power.change") throws -> SpotRun {
        try script(toml: "\(toml)\n[on]\n\(on)", """
        in=$(cat)
        printf '%s|%s\\n' "$*" "$(printf '%s\\n' "$in" | grep -E '^(input\\.|event|item\\.|search)' | grep -v '^input\\.openspot\\.event=' | tr '\\n' ' ')" >> '\(path("calls"))'
        case "$1" in \(view)) printf 'text=a\\ntitle=A\\n' ;; esac
        """)
        return try sheet()
    }

    private var calls: [String] {
        log("calls")
    }

    func testAnOpenOfTheSheetCallsShowWithNoEvent() async throws {
        let sheet = try spot("every = 600")

        sheet.open {}

        try await wait("the show") { self.calls == ["show|"] }
    }

    func testAShowGetsTheEventThatAskedForItAsAnInput() async throws {
        menuBar.insert("script")
        try script(toml: "[on]\n\"openspot.panel.open\" = true", """
        printf '%s|%s\\n' "$*" "$(grep '^input\\.openspot\\.event=' | tr '\\n' ' ')" >> '\(path("calls"))'
        printf 'text=a\\ntitle=A\\n'
        """)
        _ = try sheet()

        runs.panelOpened()

        try await wait("the show of the open") { self.calls.contains("show|input.openspot.event=openspot.panel.open ") }
    }

    func testASpotReadsItsOwnSecretWithSettingGet() async throws {
        takeCalls()
        try AppPlaces.test(["OPENSPOT_CONFIG": folder.path]).secrets.keep("MARKER-5b1e", key: "token", of: "script")
        try script(toml: "[settings]\ntoken = { type = 'secret' }\n[on]\n\"openspot.sheet.open\" = true", """
        '\(client)' setting get token > '\(path("read"))'
        printf 'text=a\\ntitle=A\\n'
        """)
        let sheet = try sheet()

        sheet.open {}

        try await wait("the read") { self.log("read") == ["MARKER-5b1e"] }
    }

    func testACommandCallsCommandWithItsNameAndText() async throws {
        let sheet = try spot("command = [\"snooze\"]")

        _ = try await sheet.launch(CommandAction.word("snooze"), search: SearchQuery(text: "tomorrow"))

        try await wait("the command") { self.calls == ["command|input.openspot.name=snooze input.openspot.text=tomorrow "] }
    }

    func testAFormThatACommandAnswersWithSendsItsValuesToCommandWithTheWord() async throws {
        try script(toml: "[on]\ncommand = [\"snooze\"]", """
        in=$(cat)
        printf '%s|%s\\n' "$*" "$(printf '%s\\n' "$in" | grep '^input\\.' | tr '\\n' ' ')" >> '\(path("calls"))'
        case "$in" in
          *input.until=*) ;;
          *) printf 'form=\\ntitle=Snooze\\n\\nfield=until\\ntitle=Until\\n' ;;
        esac
        """)
        let sheet = try sheet()
        let word = CommandAction.word("snooze")

        let answer = try await sheet.launch(word, search: SearchQuery(text: ""))
        guard case .form(let form) = answer else { return XCTFail("no form: \(answer)") }
        var draft = FormDraft(form: form)
        draft.set("tomorrow", for: "until")
        _ = try await sheet.submit(word, item: nil, draft: draft)

        try await wait("the submit") { self.calls.count == 2 }
        XCTAssertEqual(calls, ["command|input.openspot.name=snooze input.openspot.text= ", "command|input.openspot.name=snooze input.until=tomorrow "])
    }

    func testWordsTypedAfterAButtonFillTheTextInputOfItsActionAndNoWordsAskWithItsForm() async throws {
        let sheet = try spot("\"openspot.sheet.open\" = true", toml: "[actions.start]\ninputs.minutes = { type = 'text', required = true }")
        let start = CommandAction(id: "start", title: "Keep awake for…", scope: .spot)

        let empty = try await sheet.launch(start, search: SearchQuery(text: "", layouts: []))
        _ = try await sheet.launch(start, search: SearchQuery(text: "45", layouts: []))

        guard case .form(let form) = empty else { return XCTFail("no form: \(empty)") }
        XCTAssertEqual(form.fields.map(\.name), ["minutes"])
        try await wait("the start") { self.calls == ["start|input.minutes=45 "] }
    }

    func testWordsTypedAfterAButtonFillItsFirstTextInputAndAskForTheOtherRequiredInputs() async throws {
        let sheet = try spot("\"openspot.sheet.open\" = true", toml: "[actions.new]\ninputs.url = { type = 'text', required = true }\ninputs.title = { type = 'text', required = true }")
        let new = CommandAction(id: "new", title: "New link", scope: .spot)

        let answer = try await sheet.launch(new, search: SearchQuery(text: "example.com", layouts: []))

        guard case .form(let form) = answer else { return XCTFail("no form: \(answer)") }
        XCTAssertEqual(form.title, "New link")
        XCTAssertEqual(form.fields.map(\.name), ["url", "title"])
        XCTAssertEqual(FormDraft(form: form).values["url"], "example.com")
        XCTAssertEqual(calls, [])
    }

    func testThePanelSearchCallsSearchWithItsText() async throws {
        let sheet = try spot("search = \"^https\"")

        runs.raise(.query("https://a.com"))

        try await wait("the search") { self.calls == ["search|input.openspot.query=https://a.com "] }
        try await wait("the answer") { sheet.answers.map(\.run) == ["a"] }
    }

    func testASearchGetsEachFormOfItsTextAsAlt() async throws {
        _ = try spot("search = \".\"")

        runs.raise(.query("ыфа"))

        try await wait("the search") { self.calls.count == 1 }
        XCTAssertTrue(calls[0].hasPrefix("search|input.openspot.query=ыфа "), calls[0])
        XCTAssertTrue(calls[0].contains("input.openspot.alt=yfa "), calls[0])
    }

    func testATextTypedInTheSheetGetsEachFormOfItAsAlt() async throws {
        let sheet = try spot("\"openspot.sheet.text\" = true", view: "show|openspot.sheet.text")
        sheet.open {}
        try await wait("the show") { self.calls == ["show|"] }

        sheet.search("ыфа")

        try await wait("the text") { self.calls.count == 2 }
        XCTAssertTrue(calls[1].hasPrefix("openspot.sheet.text|input.openspot.value=ыфа "), calls[1])
        XCTAssertTrue(calls[1].contains("input.openspot.alt=yfa "), calls[1])
    }

    func testASystemEventCallsTheHandlerOfItsNameWithItsValue() async throws {
        menuBar.insert("script")
        _ = try spot("\"openspot.power.change\" = true")
        try await wait("the first show") { self.calls == ["show|"] && !self.runs.isShowing }

        runs.raise(.named(EventName.powerChange, value: "ac"))

        try await wait("the event") { self.calls == ["show|", "openspot.power.change|input.openspot.value=ac "] }
    }

    func testAClipboardCopyCallsClipboardChange() async throws {
        menuBar.insert("script")
        _ = try spot("\"openspot.clipboard.change\" = true", view: "show|openspot.clipboard.change")
        try await wait("the first show") { self.calls == ["show|"] && !self.runs.isShowing }

        runs.raise(.named(EventName.clipboard, value: nil))

        try await wait("the event") { self.calls == ["show|", "openspot.clipboard.change|"] }
    }

    func testAnEventHandlerIsARead() async throws {
        takeCalls()
        menuBar.insert("script")
        try script(toml: "[on]\n\"openspot.power.change\" = true", """
        case "$1" in
          openspot.power.change) '\(client)' spot open other 2>> '\(path("errors"))' ;;
          *) printf 'text=a\\ntitle=A\\n' ;;
        esac
        """)
        _ = try sheet()
        try await wait("the first show") { !self.runs.isShowing && self.log() == ["show"] }

        runs.raise(.named(EventName.powerChange, value: "ac"))

        try await wait("the refusal") { self.log("errors").contains { $0.contains("cannot run in a show") } }
    }

    func testADropCallsDropWithEachFile() async throws {
        let sheet = try spot("every = 600", toml: "[actions.drop]\ntakes = ['txt']\ninputs.file = { type = '[file]', required = true }")
        let file = folder.appendingPathComponent("a.txt")
        try "a".write(to: file, atomically: true, encoding: .utf8)

        XCTAssertTrue(sheet.drop(paths: [file.path]))

        try await wait("the drop") { self.calls.first == "drop|input.file=\(file.path) " }
    }

    func testADragCallsDragWithEachItem() async throws {
        let sheet = try spot("every = 600")

        sheet.dragged([SpotItem(title: "A", run: "a"), SpotItem(title: "B", run: "b")])

        try await wait("the drag") { self.calls.first == "drag|input.openspot.item=a input.openspot.item=b " }
    }

    func testAKeyRecordedOnARowCallsItsIDWithTheKey() async throws {
        let sheet = try spot("every = 600")

        sheet.set(SpotItem(title: "Key", run: "panel-key"), to: "cmd+k")

        try await wait("the key") { self.calls.first == "panel-key|input.openspot.value=cmd+k " }
    }

    func testAPickOfASwitchRowCallsItsIDWithItsNewValue() async throws {
        let sheet = try spot("every = 600")

        sheet.pick(SpotItem(title: "Lid", run: "lid", isOn: false, isToggle: true))

        try await wait("the switch") { self.calls.first == "lid|input.openspot.value=true " }
    }

    func testAPressOfAnItemCallsPressWithTheItem() async throws {
        let sheet = try spot("every = 600")

        sheet.pick(SpotItem(title: "A", run: "a", fields: [.init(key: "data.url", value: "x")]))

        try await wait("the press") { self.calls.first == "press|input.openspot.item=a input.openspot.item.data.url=x " }
    }

    func testAnActionOfAnItemCallsItsIDWithTheItemAndItsOwnKeys() async throws {
        let sheet = try spot("every = 600")
        let action = try XCTUnwrap(CommandAction(id: "remove", block: TextBlock(fields: [.init(key: "button", value: "remove"), .init(key: "title", value: "Remove")])))

        sheet.run(action, item: SpotItem(title: "A", run: "a", fields: [.init(key: "data.url", value: "x")]))

        try await wait("the action") { self.calls.first == "remove|input.openspot.item=a input.openspot.item.data.url=x " }
    }

    func testTheRouteOfThePageIsAnInput() async throws {
        let sheet = try spot("every = 600", toml: "pages = [\"date\"]")
        sheet.open {}
        try await wait("the show") { self.calls == ["show|"] && !self.runs.isShowing }

        sheet.show(FlowSheet(spot: "script", route: "date", title: "Date"))

        try await wait("the show of the page") { self.calls.last == "show|input.openspot.route=date " }
    }

    func testASendFromAViewCallsTheActionOfItsNodeWithTheValue() async throws {
        let sheet = try spot("every = 600", toml: "[actions.note]\ninputs.value = \"text\"")

        sheet.setCardPart("note", to: "hi")

        try await wait("the send") { self.calls.first == "note|input.openspot.value=hi " }
    }

    func testTheClockCallsEveryWhileAPlaceShows() async throws {
        menuBar.insert("script")
        _ = try spot("every = 1")
        try await wait("the first tick") { self.calls == ["every|"] && !self.runs.isShowing }

        time += 1

        try await wait("the next tick") { self.calls == ["every|", "every|"] }
    }
}
