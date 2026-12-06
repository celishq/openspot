import XCTest
@testable import OpenspotCore

final class SpotStandingsTests: XCTestCase {
    private func standing(_ id: String, settings: [Manifest.Setting] = []) -> SpotStanding {
        SpotStanding(Spot(id: id, name: id, url: URL(fileURLWithPath: "/tmp/\(id).js"), settings: settings), statuses: [:], last: [:], refused: [:])
    }

    func testAnAppSpotWithSettingsIsListedAndOneWithoutIsNot() {
        let setting = Manifest.Setting(Manifest.Parameter(files: ["~"]))
        let standings = SpotStandings(loaded: [standing("openspot/history", settings: [setting]), standing("openspot/quit"), standing("cups")])

        XCTAssertEqual(standings.all.map(\.id), ["cups", "openspot/history"])
    }
}
