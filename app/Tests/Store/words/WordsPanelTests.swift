import XCTest
@testable import OpenspotCore

@MainActor
final class WordsPanelTests: PanelCase {
    override func launch() {
        super.launch()
        takeCalls()
    }

    override func setUp() async throws {
        try await super.setUp()
        try FileManager.default.copyItem(at: Repo.spot("words"), to: spots.appendingPathComponent("words.spot"))
        _ = try model.files.config.change { $0.arrangement.set(isOnPanel: true, of: "words") }
    }

    private func book() throws -> URL {
        let data = try XCTUnwrap(ScriptProcess.environment(base: model.runs.environment, app: "", dataName: "words")["OPENSPOT_DATA"])
        return URL(fileURLWithPath: data).appendingPathComponent("words.json")
    }

    private func keep(_ fronts: String...) throws {
        let words = fronts.map { #"{"id":"\#($0)","deck":"Spanish","front":"\#($0)","back":"\#($0)-back","example":""}"# }
        try FileManager.default.createDirectory(at: book().deletingLastPathComponent(), withIntermediateDirectories: true)
        try #"{"words":[\#(words.joined(separator: ","))]}"#.write(to: book(), atomically: true, encoding: .utf8)
    }

    private var kept: String {
        (try? String(contentsOf: book(), encoding: .utf8)) ?? ""
    }

    private func node(_ id: String) -> String? {
        let node = model.runsByID["words"]?.state.face.node(id)
        return node?.value ?? node?.title
    }

    private func key(_ name: String, isCommand: Bool = false) -> Bool {
        model.handlePanelKey(ActionKey(name: name, isCommand: isCommand))
    }

    func testTheKeysOfTheCardShowTheAnswerAndTakeItUntilTheCardLeaves() async throws {
        try keep("sol", "mar")
        await openPanel()
        try await wait("both words on the card") { self.node("sol.front.word") == "sol" && self.node("mar.front.word") == "mar" }
        XCTAssertNil(node("sol.front.answer"))
        model.selection = .card(try XCTUnwrap(model.visible.firstIndex { $0.id == "words" }))

        XCTAssertTrue(key("return", isCommand: true))
        try await wait("the answer") { self.node("sol.front.answer") == "sol-back" }
        XCTAssertNil(node("mar.front.answer"))

        XCTAssertTrue(key("return", isCommand: true))
        try await wait("the next word alone") { self.node("sol.front.word") == nil && self.node("mar.front.word") == "mar" }

        XCTAssertTrue(key("return", isCommand: true))
        try await wait("its answer") { self.node("mar.front.answer") == "mar-back" }
        XCTAssertTrue(key("backspace"))
        try await wait("no card") { self.model.runsByID["words"]?.state.face.node("due") == nil }

        XCTAssertTrue(kept.contains(#""knew": true"#) && kept.contains(#""knew": false"#), kept)
        XCTAssertNil(model.openSheetID)
        XCTAssertTrue(model.isShown)
    }

    func testTheCardIsFourByTwoAndOffersNoOtherSize() async throws {
        try keep("sol")
        await openPanel()
        try await wait("the word on the card") { self.node("sol.front.word") == "sol" }

        let card = try XCTUnwrap(model.card(id: "words"))
        XCTAssertEqual(card.size, .large)
        XCTAssertEqual(model.sizes(of: card), [.large])
    }

    func testTheFirstWordComesFromTheFormOfTheGuideAndThenTheListShowsIt() async throws {
        await openPanel()
        model.press("words")
        try await wait("the guide") { self.model.openSheetID == "words" && self.model.runsByID["words"]?.state.face.node("guide") != nil }

        XCTAssertTrue(key("return", isCommand: true))
        try await wait("the form") { self.model.form != nil }
        model.setFormValue("la cuchara", for: "front")
        model.setFormValue("the spoon", for: "back")
        model.setFormValue("Spanish", for: "named")
        model.submitForm()

        try await wait("the word in the list") { self.model.form == nil && self.titles.contains("la cuchara") }
        XCTAssertTrue(kept.contains(#""deck": "Spanish""#), kept)
    }

    func testReturnOnAWordOpensItsFormAndASaveChangesTheWord() async throws {
        try keep("sol", "mar")
        await openPanel()
        model.press("words")
        try await wait("the list") { self.model.openSheetID == "words" && self.titles.contains("sol") }

        XCTAssertTrue(key("down"))
        XCTAssertTrue(key("return"))
        try await wait("the form of the word") { self.model.form?.draft.values["front"] == "sol" }
        XCTAssertEqual(model.form?.draft.values["into"], "deck:Spanish")
        model.setFormValue("the sun", for: "back")
        model.submitForm()

        try await wait("the list with the change") { self.model.form == nil && self.kept.contains(#""back": "the sun""#) }
        XCTAssertTrue(model.isShown)
    }
}
