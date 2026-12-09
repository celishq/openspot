import XCTest
@testable import OpenspotCore

@MainActor
final class FilesOutTests: PanelCase {
    override func setUp() async throws {
        try await super.setUp()
        takeCalls()
    }

    func testAnItemCarriesTheFileThatItNamesFromTheRoot() {
        let outputCheck = FrameCheck(text: "item=a\nfile=/Users/me/a.png\n\nitem=b\nfile=b.png\n\nitem=c\n")
        let output = outputCheck.output

        XCTAssertEqual(output.items.map(\.file), ["/Users/me/a.png", nil, nil])
        XCTAssertTrue(outputCheck.partFaults.contains("the item b names the file b.png, which does not start with /"))
    }

    func testAComponentCannotTakeTheIdDragBesideRowsWithFiles() {
        let filesCheck = FrameCheck(text: "text=a\nfile=/a.png\n\nbutton=drag\ntitle=Drag\n\nfield=note\n")
        let noneCheck = FrameCheck(text: "text=a\n\nbutton=drag\ntitle=Drag\n\nfield=note\n")

        XCTAssertTrue(filesCheck.partFaults.contains("an action cannot be called drag"))
        XCTAssertFalse(noneCheck.partFaults.contains("an action cannot be called drag"))
    }

    func testTheDragCallNamesEachRow() {
        XCTAssertEqual(ScriptEntry.drag.message(["a", "b c"]).block(id: 1, token: "t"), "call=1\ntoken=t\narg=drag\ninput.openspot.item=a\ninput.openspot.item=b c\n\n")
    }

    func testADragOutTellsTheScriptAndADragOfEveryFileClosesTheFloat() async throws {
        let body = """
        case "$1" in
          show) printf 'item=a\\nfile=/a.png\\n\\nitem=b\\nfile=/b.png\\n\\nitem=c\\n' ;;
          drag) items=$(\(TestSpot.input("item")) | tr '\\n' ' '); \(TestSpot.notify) "Took ${items% }" ;;
        esac
        """
        try "#!/bin/sh\n\(body)\n".writeScript(to: spots.spotFile("shelf"), toml: "places = ['card']")
        await model.reload()
        model.press(GlobalKey(spot: "shelf", act: .float, trigger: .shake))
        try await wait("the rows") { model.runsByID["shelf"]?.list.shown.count == 3 }
        let rows = try XCTUnwrap(model.runsByID["shelf"]?.list.shown)

        model.dragOut([rows[0]], of: "shelf")

        try await wait("the drag") { host.confirms == ["Took a"] }
        XCTAssertEqual(host.landings, [])

        model.dragOut([rows[0], rows[1]], of: "shelf")

        XCTAssertEqual(host.landings, ["shelf"])
        try await wait("the drag of all") { host.confirms == ["Took a", "Took a b"] }
    }
}
