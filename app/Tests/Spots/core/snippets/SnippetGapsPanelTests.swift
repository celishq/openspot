import XCTest
@testable import OpenspotCore

@MainActor
final class SnippetGapsPanelTests: AttachmentCase {
    private let board = FakeClipboard(text: "from the clipboard")

    override func setUpFolder() throws {
        try FileManager.default.createDirectory(at: core, withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: Repo.root.appendingPathComponent("core/snippets.spot"), to: core.appendingPathComponent("snippets.spot"))
    }

    override func setUp() async throws {
        try await super.setUp()
        takeCalls(mac: Mac(clipboard: board))
    }

    private func keep(_ content: String) throws {
        let data = configFolder.appendingPathComponent("data/snippets")
        try FileManager.default.createDirectory(at: data, withIntermediateDirectories: true)
        let list = [["id": "1", "title": "Reply", "content": content, "fills": true]] as [[String: Any]]
        try JSONSerialization.data(withJSONObject: list).write(to: data.appendingPathComponent("snippets.json"))
    }

    private func open() async throws {
        await openPanel()
        try await wait("the snippet") { self.model.runsByID["snippets"]?.list.all.first?.title == "Reply" }
    }

    private var copied: String {
        board.text()
    }

    func testTextAfterANameFillsTheGapAndTheClipboardAndClosesThePanel() async throws {
        try keep("Hi {name}: {clipboard}")
        try await open()

        model.query = "reply Ann Lee"
        model.selection = .card(0)
        model.runSelected()

        try await wait("the copy") { self.copied == "Hi Ann Lee: from the clipboard" }
        try await wait("the panel to close") { self.host.dismissals == 1 }
    }

    func testReturnAsksForTheGapsAndTheFormCopiesTheTextAndClosesThePanel() async throws {
        try keep("Hi {name}, {note}: {clipboard}")
        try await open()

        model.query = "reply Ann"
        model.selection = .card(0)
        model.runSelected()
        try await wait("the form") { self.model.form?.draft.form.fields.count == 2 }
        XCTAssertEqual(host.dismissals, 0)
        XCTAssertEqual(model.form?.draft.values["gap-0"], "Ann")

        model.setFormValue("thanks", for: "gap-1")
        model.submitForm()

        XCTAssertEqual(host.dismissals, 1)
        try await wait("the copy") { self.copied == "Hi Ann, thanks: from the clipboard" }
    }

    func testTextHandedOverByTabFillsTheSnippetThatIsPicked() async throws {
        try keep("Hi {name}")
        try source(adds: "text=Ann")
        try await open()
        try await wait("the text") { self.chips.first?.value != nil }
        XCTAssertTrue(model.handleKey(ActionKey(name: "tab")))
        XCTAssertTrue(model.menu?.shown.contains { $0.title == "Fill a Snippet…" } == true)

        try pressAction("Fill a Snippet…")
        try await wait("the snippets that take it") { self.model.openSheetID == "snippets" && self.titles == ["Reply"] }
        model.runSelectedItem()

        try await wait("the copy") { self.copied == "Hi Ann" }
        XCTAssertEqual(host.dismissals, 1)
    }
}
