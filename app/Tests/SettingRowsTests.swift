import XCTest
@testable import OpenspotCore

final class SettingRowsTests: XCTestCase {
    private func row(_ spot: String, _ key: String, _ kind: SettingRow.Kind, in section: SettingsPage.Section? = nil) -> SettingRow {
        SettingRow(spot: spot, name: spot, key: key, title: key, value: nil, kind: kind, section: section, icon: "")
    }

    func testEachRowNamesThePageThatShowsIt() {
        let all = [
            row(ReservedSetting.appSpot, "slow", .toggle, in: .developer),
            row("cups", "alias", .field),
            row("cups", "key.fill", .key),
            row("openspot/updates", "key.update", .key),
            row("openspot/updates", "alias", .field),
        ]
        let rows = SettingRows(all, taken: TakenKeys(all), spots: ["cups"])

        XCTAssertEqual(all.map { rows.page(of: $0) }, [.top(.developer), .spotOf("cups"), .spotOf("cups"), .top(.keyboard), nil])
        XCTAssertEqual(rows.shown.map(\.item), Array(all.map(\.item).dropLast()))
    }
}
