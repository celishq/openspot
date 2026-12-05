import XCTest
@testable import OpenspotCore

final class CardDropTests: PanelCase {
    func testADropOnACardWhoseReturnOpensItsSheetOpensItWithTheFocusAndOnAnyOtherCardClosesThePanel() async throws {
        try script("shelf", toml: "[actions.drop]\ntakes = ['*']\ninputs.file = { type = '[file]', required = true }", "case \"$1\" in show) printf 'item=a\\ntitle=A\\n' ;; esac")
        try script("plain", toml: "[actions.go]\ntitle = 'Go'\n[actions.drop]\ntakes = ['*']\ninputs.file = { type = '[file]', required = true }", "true")
        _ = try model.files.config.change { $0.arrangement.set(isOnPanel: true, of: "plain") }
        await model.reload()
        model.isShown = true
        model.panelWillShow()
        let file = folder.appendingPathComponent("a.txt")
        try Data().write(to: file)

        host.draggedPaths = [file.path]
        model.followDrag()
        try await wait("the kinds of the dragged file") { self.model.acceptsDrop([file.path], on: "plain") }
        XCTAssertTrue(model.drop([file.path], on: "plain"))
        XCTAssertEqual(host.dismissals, 1)
        XCTAssertNil(model.openSheetID)

        host.draggedPaths = [file.path]
        model.followDrag()
        try await wait("the kinds of the dragged file") { self.model.acceptsDrop([file.path], on: "shelf") }
        XCTAssertTrue(model.drop([file.path], on: "shelf"))
        try await wait("the sheet of the shelf") { self.model.openSheetID == "shelf" && self.titles == ["A"] }
        XCTAssertEqual(host.dismissals, 1)
        XCTAssertTrue(model.holdsFocus)
    }

    func testADropThatSeveralActionsTakeOpensTheMenuWithOnlyThoseActionsAndTheFilesAsItsHead() async throws {
        let log = folder.appendingPathComponent("log").path
        try script("photos", toml: "[actions.go]\ntitle = 'Go'\n[actions.keep]\ntitle = 'Keep'\ninputs.files = { type = '[file]', required = true }\n[actions.shrink]\ntakes = ['png']\ninputs.files = { type = '[file]', required = true }\n[actions.print]\ntakes = ['pdf']\ninputs.files = { type = '[file]', required = true }", "echo \"$1 $(sed -n 's/^input\\.files=//p')\" >> '\(log)'")
        await model.reload()
        model.isShown = true
        model.panelWillShow()
        let file = folder.appendingPathComponent("a.png")
        try Data().write(to: file)

        host.draggedPaths = [file.path]
        model.followDrag()
        try await wait("the kinds of the dragged file") { self.model.acceptsDrop([file.path], on: "photos") }
        XCTAssertTrue(model.drop([file.path], on: "photos"))

        XCTAssertEqual(model.menu?.rows.compactMap(\.action?.title), ["Keep", "shrink"])
        XCTAssertNotNil(model.menu?.head)
        guard case .files(let files)? = model.menuTarget?.thing?.payload else { return XCTFail("no files in the menu") }
        XCTAssertEqual(files.paths, [file.path])
        XCTAssertFalse(FileManager.default.fileExists(atPath: log))

        model.menu?.move(by: 1)
        model.pressMenu()

        try await wait("the run of the action") { (try? String(contentsOfFile: log, encoding: .utf8)) == "shrink \(file.path)\n" }
        XCTAssertNil(model.menu)
    }
}
