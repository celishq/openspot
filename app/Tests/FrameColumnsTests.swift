import XCTest
@testable import OpenspotCore

final class FrameColumnsTests: XCTestCase {
    private let apps = """
    box=apps
    role=list

    item=/Applications/Safari.app
    parent=apps
    title=Safari
    icon=/Applications/Safari.app
    value=true

    item=/Applications/Notes.app
    parent=apps
    title=Notes
    hides=quit
    """

    func testItemsWithNoClassesAreAList() {
        let output = Frame(text: apps)

        XCTAssertEqual(output.columns, 1)
        XCTAssertEqual(output.perLine, 1)
        XCTAssertEqual(output.tree.node("apps")?.kind, .items)
        XCTAssertEqual(output.items.map(\.title), ["Safari", "Notes"])
    }

    func testItemsInAGridOfColumnsAreTiles() {
        let outputCheck = FrameCheck(text: "frame=\nclass=gap-inner\n\nfield=tone\ntype=choice\n\noption=none\nparent=tone\ntitle=Yellow\n\nbox=a\nrole=list\nclass=grid grid-cols-7\n\nitem=x\nparent=a\ntitle=x\n")
        let output = outputCheck.output

        XCTAssertEqual(output.columns, 7)
        XCTAssertEqual(output.perLine, 7)
        XCTAssertEqual(outputCheck.sheetFaults, [])
    }

    func testTheItemsShowUnderTheBlocksBeforeThem() throws {
        let outputCheck = FrameCheck(text: "frame=\nclass=gap-inner\n\ntext=note\ntitle=Note\n\nbox=list\nrole=list\n\nbutton=copy\nparent=list\ntitle=Copy\n\nitem=a\nparent=list\ntitle=A\n")
        let output = outputCheck.output

        XCTAssertEqual(output.tree.children, ["note", "list"])
        XCTAssertEqual(output.actions.map(\.id), ["copy"])
        XCTAssertTrue(try XCTUnwrap(SheetParts(output: output)).showsRows)
        XCTAssertEqual(outputCheck.sheetFaults, [])
    }
}
