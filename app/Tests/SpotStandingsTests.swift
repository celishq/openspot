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

    func testOnlyASpotThatSpotAddAddedOffersAllowForAUseItDidNotDeclare() {
        let spots = [Spot(id: "mint", name: "Mint", url: URL(fileURLWithPath: "/s/mint.spot/mint.sh")), Spot(id: "clipboard-history", name: "Clipboard History", url: URL(fileURLWithPath: "/c/clipboard-history.spot/history.js"))]
        let scan = ScanResult(files: [SpotFile(id: "spots", spots: spots)], refused: []).allowing([SpotLock.Entry(source: "/s/mint.spot", commit: nil, paths: ["mint.spot"], hash: nil, uses: [])])
        let standings = scan.scripts.map { SpotStanding($0, statuses: [:], last: [:], refused: [.spots: Date()]) }

        XCTAssertEqual(standings.map(\.readiness), [.review, .review])
        XCTAssertEqual(standings.map(\.fix), ["Allow…", nil])
        XCTAssertEqual(standings.last?.banner?.line, "It tried spots, which it didn’t declare. It comes with Openspot, so an update of Openspot fixes it.")
    }

    func testSpotAddThatOnlyAddsASpotChangesItsStandings() {
        let spot = Spot(id: "mint", name: "Mint", url: URL(fileURLWithPath: "/s/mint.spot/mint.sh"))
        let added = ScanResult(files: [SpotFile(id: "spots", spots: [spot])], refused: []).allowing([SpotLock.Entry(source: "/s/mint.spot", commit: nil, paths: ["mint.spot"], hash: nil, uses: [])]).scripts
        let tried = Date()
        let standings = { (spots: [Spot]) in SpotStandings(loaded: spots.map { SpotStanding($0, statuses: [:], last: [:], refused: [.spots: tried]) }) }

        XCTAssertNotEqual(standings(added), standings([spot]))
    }
}
