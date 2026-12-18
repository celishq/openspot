import XCTest
@testable import OpenspotCore

@MainActor
final class TriggerCallsTests: SpotRunsCase {
    private var client: String {
        BuiltClient.url.path
    }

    private func spot(_ on: String, toml: String = "") throws -> SpotRun {
        try script(toml: "\(toml)\n[on]\n\(on)", """
        in=$(cat)
        printf '%s|%s\\n' "$*" "$(printf '%s\\n' "$in" | grep -E '^(input\\.|event|item\\.|search)' | grep -v '^input\\.openspot\\.event=' | tr '\\n' ' ')" >> '\(path("calls"))'
        case "$1" in show|every|search) printf 'item=a\\ntitle=A\\n' ;; esac
        """)
        return try sheet()
    }

    private var calls: [String] {
        log("calls")
    }

    func testASpotReadsItsOwnSecretWithSettingGet() async throws {
        takeCalls()
        try AppPlaces.test(["HOME": folder.appendingPathComponent("home").path, "OPENSPOT_CONFIG": folder.path]).secrets.keep("MARKER-5b1e", key: "token", of: "script")
        try script(toml: "[settings]\ntoken = { type = 'secret' }\n\(TestSpot.sheet)", """
        '\(client)' setting get token > '\(path("read"))'
        \(TestSpot.frame)
        """)
        let sheet = try sheet()

        sheet.open {}

        try await wait("the read") { self.log("read") == ["MARKER-5b1e"] }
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

    func testNoWordsAfterAButtonAskWithItsForm() async throws {
        let sheet = try spot("\"openspot.sheet.open\" = true", toml: "[actions.start]\ninputs.minutes = { type = 'text', required = true }")
        let start = CommandAction(id: "start", title: "Keep awake for…", scope: .spot)

        let empty = try await sheet.launch(start, search: SearchQuery(text: "", layouts: []))

        guard case .form(let form) = empty else { return XCTFail("no form: \(empty)") }
        XCTAssertEqual(form.fields.map(\.name), ["minutes"])
    }

    func testAButtonWhoseRequiredInputIsNoTextAsksWithItsForm() async throws {
        let sheet = try spot("\"openspot.sheet.open\" = true", toml: "[actions.plan]\ninputs.hour = { type = 'number', required = true }\ninputs.city = { type = 'choice', options = ['berlin', 'tokyo'], default = 'berlin' }")
        let plan = CommandAction(id: "plan", title: "Plan a call", scope: .spot)

        let answer = try await sheet.launch(plan, search: SearchQuery(text: "", layouts: []))

        guard case .form(let form) = answer else { return XCTFail("no form: \(answer)") }
        XCTAssertEqual(form.fields.map(\.name), ["hour", "city"])
        XCTAssertEqual(calls, [])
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
        let sheet = try spot("search = true")

        runs.raise(.query("https://a.com"))

        try await wait("the search") { self.calls == ["search|input.openspot.query=https://a.com "] }
        try await wait("the answer") { sheet.answers.map(\.run) == ["a"] }
    }

    func testAnEventHandlerIsARead() async throws {
        takeCalls()
        menuBar.insert("script")
        try script(toml: "[on]\n\"openspot.power.change\" = true", """
        case "$1" in
          openspot.power.change) '\(client)' spot open other 2>> '\(path("errors"))' ;;
          *) \(TestSpot.frame) ;;
        esac
        """)
        _ = try sheet()
        try await wait("the first show") { !self.runs.isShowing && self.log() == ["show"] }

        runs.raise(.named(EventName.powerChange, value: "ac"))

        try await wait("the refusal") { self.log("errors").contains { $0.contains("cannot run in a show") } }
    }

    func testTheClockCallsEveryWhileAPlaceShows() async throws {
        menuBar.insert("script")
        _ = try spot("every = 1")
        try await wait("the first tick") { self.calls == ["every|"] && !self.runs.isShowing }

        time += 1

        try await wait("the next tick") { self.calls == ["every|", "every|"] }
    }
}
