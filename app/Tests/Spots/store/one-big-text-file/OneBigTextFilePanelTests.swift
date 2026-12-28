import XCTest
@testable import OpenspotCore

@MainActor
final class OneBigTextFilePanelTests: PanelCase {
    private let id = "one-big-text-file"

    override func launch() {
        super.launch()
        takeCalls()
    }

    override func setUp() async throws {
        try await super.setUp()
        try FileManager.default.copyItem(at: Repo.spot(id), to: spots.appendingPathComponent("\(id).spot"))
        _ = try model.files.config.change { $0.arrangement.set(isOnPanel: true, of: self.id) }
    }

    private var data: URL {
        get throws {
            URL(fileURLWithPath: try XCTUnwrap(ScriptProcess.environment(base: model.runs.environment, app: "", dataName: id)["OPENSPOT_DATA"]))
        }
    }

    private var file: URL {
        get throws { try data.appendingPathComponent("notes.md") }
    }

    private var kept: String {
        (try? String(contentsOf: file, encoding: .utf8)) ?? ""
    }

    private var preview: String? {
        guard case .blocks(let tree) = model.peekPane.peek?.look else { return nil }
        return tree.node("formatted")?.value
    }

    private func openSheet() async throws {
        await openPanel()
        model.press(id)
        try await wait("the text area") { self.model.openParts?.selectedPart?.id == "notes" }
        model.followHint()
    }

    func testWhatPeopleTypeIsKeptAndFollowedByThePreview() async throws {
        try await openSheet()
        let surface = FakeTextSurface()
        try await wait("the file") { self.model.runsByID[self.id]?.textFiles["notes"]?.phase == .ready }
        let file = try XCTUnwrap(model.runsByID[id]?.textFiles["notes"])
        file.attach(surface)
        try await wait("the heading of today") { surface.words.hasPrefix("## 20") }
        let heading = surface.words

        XCTAssertTrue(model.handlePanelKey(ActionKey(name: "p", isCommand: true)))
        surface.type("- [ ] Call Anna\n", in: file)

        try await wait("the kept words") { self.kept == heading + "- [ ] Call Anna\n" }
        try await wait("the preview") { self.preview?.hasSuffix("- [ ] Call Anna") == true }
        XCTAssertEqual(surface.words, heading + "- [ ] Call Anna\n")
    }

    func testALineFoundInTheSearchOpensItsDay() async throws {
        try FileManager.default.createDirectory(at: data, withIntermediateDirectories: true)
        try "## 2026-12-28\n\nmilk\n\n## 2026-12-20\n\n- [ ] Call Anna\n".write(to: file, atomically: true, encoding: .utf8)
        await openPanel()

        model.search("anna")
        try await wait("the line") { self.model.visible.contains { $0.item?.title == "Call Anna" } }
        model.selection = .card(try XCTUnwrap(model.visible.firstIndex { $0.item?.title == "Call Anna" }))
        XCTAssertTrue(model.handlePanelKey(ActionKey(name: "return")))

        try await wait("its day") { self.model.openParts?.tree.node("day")?.value == "- [ ] Call Anna" }
    }
}
