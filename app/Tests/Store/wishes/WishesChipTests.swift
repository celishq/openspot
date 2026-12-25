import XCTest
@testable import OpenspotCore

@MainActor
final class WishesChipTests: AttachmentCase {
    func testAddWishOnALinkChipLoadsThenOpensTheFormAndSaveKeepsTheWishAndClosesTheSheet() async throws {
        let link = "https://shop.example/p/\(UUID().uuidString.prefix(8))"
        let data = try XCTUnwrap(ScriptProcess.environment(base: model.runs.environment, app: "", dataName: "wishes")["OPENSPOT_DATA"])
        FakeWeb.answers.withLock { $0[link] = FakeWeb.Answer(status: 200, body: Data(#"<title>Desk lamp</title><meta property="product:price:amount" content="40"><meta property="product:price:currency" content="EUR">"#.utf8), headers: ["Content-Type": "text/html"]) }
        model.runs.fetch = Fetch(configuration: FakeWeb.configuration, wait: 30)
        try FileManager.default.copyItem(at: Repo.spot("wishes"), to: spots.appendingPathComponent("wishes.spot"))
        try source(adds: "url=\(link) title=Lamp app=com.apple.Safari")
        await openPanel()
        try await wait("the chip") { self.chips.first?.value != nil }
        XCTAssertTrue(model.handleKey(ActionKey(name: "tab")))

        try pressAction("Add Wish")
        try await wait("the form of the link that sends itself") { self.model.form?.draft.values["link"] == link }
        try await wait("the form filled from the page") { self.model.form?.draft.values["name"] == "Desk lamp" }

        XCTAssertEqual(model.form?.draft.values["name"], "Desk lamp")
        XCTAssertEqual(model.form?.draft.values["price"], "40 EUR")
        model.submitForm()
        try await wait("the wish kept and the sheet closed") { self.model.form == nil && self.model.openSheetID == nil }
        try await wait("the wish in the book") { (try? String(contentsOfFile: data + "/Wishes.md", encoding: .utf8))?.contains("[Desk lamp](\(link)) — 40 EUR") == true }
    }

    func testReturnOnALinkPastedInTheSheetOpensItsFormAndSaveShowsItSelectedInTheWholeList() async throws {
        let link = "https://shop.example/p/\(UUID().uuidString.prefix(8))"
        FakeWeb.answers.withLock { $0[link] = FakeWeb.Answer(status: 200, body: Data("<title>Desk lamp</title>".utf8), headers: ["Content-Type": "text/html"]) }
        model.runs.fetch = Fetch(configuration: FakeWeb.configuration, wait: 30)
        try FileManager.default.copyItem(at: Repo.spot("wishes"), to: spots.appendingPathComponent("wishes.spot"))
        await openPanel()
        model.press("wishes")
        try await wait("the list") { self.model.openSheetID == "wishes" && self.model.openItems?.shown.contains { $0.title == "Share list" } == true }

        model.search(link)
        try await wait("Add wish in place of Share list") { self.model.createAction?.title == "Add wish" && self.model.openItems?.shown.isEmpty == true }
        XCTAssertEqual(model.hint.text.components(separatedBy: "   ").first, "⏎ Add wish")
        XCTAssertFalse(model.hint.text.contains("⌘N"), model.hint.text)
        XCTAssertTrue(model.handlePanelKey(ActionKey(name: "return")))

        try await wait("the form filled from the page") { self.model.form?.draft.values["name"] == "Desk lamp" }
        XCTAssertEqual(model.form?.draft.values["link"], link)
        model.submitForm()

        try await wait("the kept wish") { self.model.openItems?.selectedItem?.title == "Desk lamp" }
        XCTAssertEqual(model.searchText, "")
        XCTAssertNil(model.form)
        XCTAssertEqual(model.openItems?.shown.last?.title, "Share list")
    }

    func testALinkYouHavePastedInTheSheetShowsItsWishInPlaceOfAddWish() async throws {
        let data = try XCTUnwrap(ScriptProcess.environment(base: model.runs.environment, app: "", dataName: "wishes")["OPENSPOT_DATA"])
        let book = URL(fileURLWithPath: data).appendingPathComponent("Wishes.md")
        try FileManager.default.createDirectory(at: book.deletingLastPathComponent(), withIntermediateDirectories: true)
        try "# Wishes\n\n## Home\n\n- [Desk lamp](https://shop.example/lamp?id=4)\n- [Rug](https://shop.example/rug)\n".write(to: book, atomically: true, encoding: .utf8)
        try FileManager.default.copyItem(at: Repo.spot("wishes"), to: spots.appendingPathComponent("wishes.spot"))
        await openPanel()
        model.press("wishes")
        try await wait("the wishes") { self.shownWishes == ["Desk lamp", "Rug"] }

        model.search("https://shop.example/lamp?id=4&utm_source=mail")

        try await wait("only the wish of the link") { self.shownWishes == ["Desk lamp"] }
        XCTAssertEqual(model.openItems?.selectedItem?.title, "Desk lamp")
        XCTAssertNil(model.createAction)
    }

    func testTheFootOfAWishNamesRemoveAndItsKeyTakesTheWishOutAtOnceUntilUndo() async throws {
        let data = try XCTUnwrap(ScriptProcess.environment(base: model.runs.environment, app: "", dataName: "wishes")["OPENSPOT_DATA"])
        let book = URL(fileURLWithPath: data).appendingPathComponent("Wishes.md")
        try FileManager.default.createDirectory(at: book.deletingLastPathComponent(), withIntermediateDirectories: true)
        try "# Wishes\n\n## Home\n\n- [Desk lamp](https://shop.example/lamp)\n- [Rug](https://shop.example/rug)\n".write(to: book, atomically: true, encoding: .utf8)
        try FileManager.default.copyItem(at: Repo.spot("wishes"), to: spots.appendingPathComponent("wishes.spot"))
        await openPanel()
        model.press("wishes")
        try await wait("the wishes") { self.model.openItems?.shown.contains { $0.title == "Desk lamp" } == true }
        XCTAssertTrue(["Desk lamp", "Rug"].contains(model.openItems?.selectedItem?.title), "the list opens on a wish")
        let lamp = try XCTUnwrap(model.openItems?.shown.first { $0.title == "Desk lamp" }?.run)
        try await wait("Remove at the foot as the list opens") { self.model.hint.text.contains("⌘⌫ Remove") }

        model.runsByID["wishes"]?.list.select(run: lamp)
        try await wait("Remove at the foot") { self.model.hint.text.contains("⌘⌫ Remove") }
        XCTAssertTrue(model.handlePanelKey(ActionKey(name: "backspace", isCommand: true)))

        XCTAssertEqual(shownWishes, ["Rug"])
        let undone = try XCTUnwrap(model.toasts.queue.first { $0.note.fix == .wait })
        model.toasts.press(undone.id)
        XCTAssertEqual(shownWishes, ["Desk lamp", "Rug"])
        XCTAssertEqual(model.openItems?.selectedItem?.title, "Desk lamp")

        XCTAssertTrue(model.handlePanelKey(ActionKey(name: "backspace", isCommand: true)))
        XCTAssertTrue(try String(contentsOf: book, encoding: .utf8).contains("Desk lamp"))
        let ended = try XCTUnwrap(model.toasts.queue.first { $0.note.fix == .wait })
        model.toasts.dismiss(ended.id)
        XCTAssertEqual(shownWishes, ["Rug"])
        try await wait("the wish out of the book") { (try? String(contentsOf: book, encoding: .utf8))?.contains("Desk lamp") == false }
        try await wait("the list read again") { self.model.runsByID["wishes"]?.list.lastRun == "share" && self.shownWishes == ["Rug"] }
    }

    func testARowWhoseRemovalFailsComesBackToTheList() async throws {
        try script("jars", toml: "title = 'Jars'", """
        case "$1" in
          remove) echo 'The jar is stuck.' >&2; exit 1 ;;
          *) printf 'frame=\\n\\nbox=jars\\nrole=list\\n\\nitem=plum\\nparent=jars\\ntitle=Plum\\n\\nitem=fig\\nparent=jars\\ntitle=Fig\\n\\nbutton=remove\\nparent=jars\\ntitle=Remove\\nshortcut=cmd+backspace\\nconfirm=Removing the jar.\\nclose=false\\n' ;;
        esac
        """)
        await openPanel()
        model.press("jars")
        try await wait("the jars") { self.model.openItems?.shown.map(\.title) == ["Plum", "Fig"] }

        XCTAssertTrue(model.handlePanelKey(ActionKey(name: "backspace", isCommand: true)))
        XCTAssertEqual(model.openItems?.shown.map(\.title), ["Fig"])
        let waiting = try XCTUnwrap(model.toasts.queue.first { $0.note.fix == .wait })
        model.toasts.dismiss(waiting.id)

        try await wait("the jar back") { self.model.openItems?.shown.map(\.title) == ["Plum", "Fig"] }
        XCTAssertTrue(host.notes.contains { $0.contains("The jar is stuck.") })
    }

    private var shownWishes: [String] {
        model.openItems?.shown.map(\.title).filter { ["Desk lamp", "Rug"].contains($0) }.sorted() ?? []
    }
}
