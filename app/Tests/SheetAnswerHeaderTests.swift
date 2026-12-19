import XCTest
@testable import OpenspotCore

@MainActor
final class SheetAnswerHeaderTests: SpotRunsCase {
    func testTheTitleAndDetailOfASheetsAnswerNameItsHeaderAndATypedAnswerChangesThem() async throws {
        try script(toml: "title = 'Later'\ndetail = 'Bring it back'\n\(TestSpot.sheet)\n\"openspot.sheet.text\" = true", """
        words=$(\(TestSpot.input("value")))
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

    func testAPageThatWaitsForItsAnswerShowsTheTitleOfItsRowAndNotTheDetailOfItsSpot() async throws {
        try script(toml: "title = 'Cities'\ndetail = 'The time around the world'\n\(TestSpot.sheet)", "printf 'frame=\\ntitle=Tokyo\\n\\ntext=time\\nvalue=07:03\\n'")
        let sheet = try sheet()

        sheet.show(FlowSheet(spot: sheet.spot.id, route: "tokyo", title: "Tokyo"))

        XCTAssertEqual(sheet.sheetState.title, "Tokyo")
        XCTAssertNil(sheet.sheetState.subtitle)
    }

    func testTheIconOfASheetsAnswerIsTheIconOfItsHeaderAndNotOfItsCard() async throws {
        try script(toml: "title = 'Later'\nicon = 'moon.zzz'\n\(TestSpot.sheet)", "printf 'frame=\\ntitle=Swift\\nicon=globe\\n\\nitem=a\\ntitle=A\\n'")
        let sheet = try sheet()

        sheet.show(event: .sheet)

        try await wait("the icon of the answer") { sheet.sheetState.icon == .symbol("globe") }
        XCTAssertNil(sheet.shownState.icon)
    }

    func testAnEmptyDetailInASheetsAnswerShowsNoSubtitleUnderTheTitleOfItsSpot() async throws {
        try script(toml: "title = 'Later'\ndetail = 'Bring it back'\n\(TestSpot.sheet)", "printf 'frame=\\ndetail=\\n\\ntext=a\\nvalue=A\\n'")
        let sheet = try sheet()

        sheet.show(event: .sheet)

        try await wait("no subtitle") { sheet.sheetState.subtitle == nil }
        XCTAssertEqual(sheet.sheetState.title, "Later")
        XCTAssertEqual(sheet.shownState.subtitle, "Bring it back")
    }

    func testASheetWhoseAnswerNamesNoTitleKeepsTheTitleOfItsSpot() async throws {
        try script(toml: "title = 'Later'\ndetail = 'Bring it back'\n\(TestSpot.sheet)", "printf 'item=a\\ntitle=A\\n'")
        let sheet = try sheet()

        sheet.show(event: .sheet)
        try await wait("the rows") { sheet.list.shown.map(\.run) == ["a"] }
        XCTAssertEqual(sheet.sheetState.title, "Later")
        XCTAssertEqual(sheet.sheetState.subtitle, "Bring it back")
    }
}
