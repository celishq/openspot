import XCTest
@testable import OpenspotCore

@MainActor
final class SheetAnswerHeaderTests: SpotRunsCase {
    func testTheTitleAndDetailOfASheetsAnswerNameItsHeaderAndATypedAnswerChangesThem() async throws {
        try script(toml: "title = 'Later'\ndetail = 'Bring it back'\n[on]\n\"openspot.sheet.open\" = true\n\"openspot.sheet.text\" = true", """
        words=$(sed -n 's/^input.openspot.value=//p')
        case "$1" in
          openspot.sheet.text) printf 'frame=\\ntitle=%s\\ndetail=A note\\n\\nitem=a\\ntitle=A\\n' "$words" ;;
          *) printf 'frame=\\ntitle=Swift\\ndetail=Link · from Safari\\n\\nitem=a\\ntitle=A\\n' ;;
        esac
        """)
        let sheet = try sheet()

        sheet.show(event: .sheet)
        try await wait("the header of the answer") { sheet.sheetState.title == "Swift" }
        XCTAssertEqual(sheet.sheetState.subtitle, "Link · from Safari")
        sheet.search("call mom")
        try await wait("the header of the typed answer") { sheet.sheetState.title == "call mom" }
        XCTAssertEqual(sheet.sheetState.subtitle, "A note")
    }

    func testASheetWhoseAnswerNamesNoTitleKeepsTheTitleOfItsSpot() async throws {
        try script(toml: "title = 'Later'\ndetail = 'Bring it back'\n[on]\n\"openspot.sheet.open\" = true", "printf 'item=a\\ntitle=A\\n'")
        let sheet = try sheet()

        sheet.show(event: .sheet)
        try await wait("the rows") { sheet.list.shown.map(\.run) == ["a"] }
        XCTAssertEqual(sheet.sheetState.title, "Later")
        XCTAssertEqual(sheet.sheetState.subtitle, "Bring it back")
    }
}
