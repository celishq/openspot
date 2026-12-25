import XCTest
@testable import OpenspotCore

final class KeyboardPageTests: XCTestCase {
    private func key(_ spot: String, _ key: String, _ value: String? = nil, in section: SettingsPage.Section? = nil) -> SettingRow {
        SettingRow(spot: spot, name: spot, key: key, title: key, value: value, kind: .key, section: section, icon: "")
    }

    private func page(target: String? = nil) -> KeyboardPage {
        let all = [
            key(ReservedSetting.appSpot, "panel-key", "option+space", in: .keyboard),
            key("openspot/quit", "open", "option+q"),
            key("openspot/updates", "key.update"),
            key("mugs", "open"),
            key("cups", "open", "option+c"),
            key("cups", "key.fill"),
            key("cups", ReservedSetting.panelShortcut, "cmd+1"),
        ]
        let rows = SettingRows(all, taken: TakenKeys(all), spots: ["cups", "mugs"])
        let standings = SpotStandings(loaded: ["mugs", "cups"].map { SpotStanding(Spot(id: $0, name: $0, url: URL(fileURLWithPath: "/tmp/\($0).js")), statuses: [:], last: [:], refused: [:]) })
        return KeyboardPage(rows: rows, spots: standings, target: target, isSet: { $0.value != nil })
    }

    func testEachKeyIsInTheGroupOfWhatItOpens() {
        let page = page()

        XCTAssertEqual(page.app.map(\.item), ["openspot/panel-key", "openspot/quit/open"])
        XCTAssertEqual(page.panel.map(\.item), ["cups/panel-shortcut"])
        XCTAssertEqual(page.spots.map(\.id), ["cups"])
        XCTAssertEqual(page.spots.first?.keys.map(\.item), ["cups/open"])
        XCTAssertEqual(page.unset.map(\.item), ["cups/key.fill", "mugs/open"])
    }

    func testAnUnsetKeyOfASpotOfTheAppShowsOnlyWhileItIsTheTarget() {
        XCTAssertEqual(page(target: "openspot/updates/key.update").app.map(\.item), ["openspot/panel-key", "openspot/quit/open", "openspot/updates/key.update"])
        XCTAssertFalse(page().unset.contains { $0.spot == "openspot/updates" })
    }
}
