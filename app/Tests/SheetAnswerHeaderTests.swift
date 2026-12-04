import XCTest
@testable import OpenspotCore

@MainActor
final class SheetAnswerHeaderTests: SpotRunsCase {
    func testTheTitleAndDetailOfASheetsAnswerNameItsHeaderAndATypedAnswerChangesThem() async throws {
        try script(toml: "title = 'Later'\ndetail = 'Bring it back'\n[on]\n\"sheet.open\" = true\n\"sheet.text\" = true", """
        words=$(sed -n 's/^input.value=//p')
        case "$1" in
          sheet.text) printf 'frame=\\ntitle=%s\\ndetail=A note\\n\\nitem=a\\ntitle=A\\n' "$words" ;;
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

    func testTheIconOfASheetsAnswerIsTheIconOfItsHeaderAndNotOfItsCard() async throws {
        try script(toml: "title = 'Later'\nicon = 'moon.zzz'\n[on]\n\"sheet.open\" = true", "printf 'frame=\\ntitle=Swift\\nicon=globe\\n\\nitem=a\\ntitle=A\\n'")
        let sheet = try sheet()

        sheet.show(event: .sheet)

        try await wait("the icon of the answer") { sheet.sheetState.icon == .symbol("globe") }
        XCTAssertNil(sheet.shownState.icon)
    }

    func testASheetWhoseAnswerNamesNoTitleKeepsTheTitleOfItsSpot() async throws {
        try script(toml: "title = 'Later'\ndetail = 'Bring it back'\n[on]\n\"sheet.open\" = true", "printf 'item=a\\ntitle=A\\n'")
        let sheet = try sheet()

        sheet.show(event: .sheet)
        try await wait("the rows") { sheet.list.shown.map(\.run) == ["a"] }
        XCTAssertEqual(sheet.sheetState.title, "Later")
        XCTAssertEqual(sheet.sheetState.subtitle, "Bring it back")
    }
}
