import XCTest
@testable import OpenspotCore

@MainActor
final class WishesChipTests: AttachmentCase {
    func testAddWishOnALinkChipLoadsThenOpensTheFormAndSaveKeepsTheWishAndClosesTheSheet() async throws {
        let link = "https://shop.example/p/\(UUID().uuidString.prefix(8))"
        let data = try XCTUnwrap(ScriptProcess.environment(base: ProcessInfo.processInfo.environment, app: "", dataName: "wishes")["OPENSPOT_DATA"])
        try? FileManager.default.removeItem(atPath: data + "/Wishes.md")
        defer { try? FileManager.default.removeItem(atPath: data + "/Wishes.md") }
        FakeWeb.answers.withLock { $0[link] = FakeWeb.Answer(status: 200, body: Data(#"<title>Desk lamp</title><meta property="product:price:amount" content="40"><meta property="product:price:currency" content="EUR">"#.utf8), headers: ["Content-Type": "text/html"]) }
        model.runs.fetch = Fetch(configuration: FakeWeb.configuration, wait: 30)
        try FileManager.default.copyItem(at: Repo.root.appendingPathComponent("store/wishes.spot"), to: spots.appendingPathComponent("wishes.spot"))
        try source(adds: "url=\(link) title=Lamp app=com.apple.Safari")
        await open()
        try await wait("the chip") { self.chips.first?.value != nil }
        XCTAssertTrue(model.handleKey(ActionKey(name: "tab")))

        try pressAction("Add Wish")
        try await wait("the form of the link that sends itself") { self.model.form?.draft.values["link"] == link }
        try await wait("the form filled from the page") { self.model.form?.draft.values["name"] == "Desk lamp" }

        XCTAssertEqual(model.form?.draft.values["name"], "Desk lamp")
        XCTAssertEqual(model.form?.draft.values["price"], "40 EUR")
        model.submitForm()
        try await wait("the wish kept and the sheet closed") { self.model.form == nil && self.model.openSheetID == nil }
        let book = try String(contentsOfFile: data + "/Wishes.md", encoding: .utf8)
        XCTAssertTrue(book.contains("[Desk lamp](\(link)) — 40 EUR"), book)
    }
}
