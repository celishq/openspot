import XCTest
@testable import OpenspotCore

@MainActor
final class TileTests: PanelCase {
    private let words = TileLayout.Words(title: 16, line: 14)

    override func setUpFolder() throws {
        try "#!/bin/sh\necho one\n".writeScript(to: storeCopy.appendingPathComponent("clock.spot/clock.sh"), toml: "title = 'Clock'\ndetail = 'Tells the time'")
        try keepStore()
    }

    private func layout(_ ids: [String], width: CGFloat, long: Set<String> = [], bare: Set<String> = [], footed: Set<String> = [], head: CGFloat = 20) -> TileLayout {
        TileLayout(sections: [.init(id: "one", head: head, tiles: ids.map { .init(id: $0, line: bare.contains($0) ? nil : long.contains($0) ? 1000 : 10, hasFoot: footed.contains($0)) })], width: width, words: words)
    }

    func testTilesFillTheWidthInAsManyColumnsAsTheLeastWidthAllowsAndNeverGrowPastTheMost() throws {
        let two = layout(["a", "b", "c"], width: 2 * SpotTokens.hubTileLeast + SpotTokens.hubTileGap)
        XCTAssertEqual(two.frame(of: "a")?.width, SpotTokens.hubTileLeast)
        XCTAssertEqual(two.frame(of: "b")?.minX, SpotTokens.hubTileLeast + SpotTokens.hubTileGap)
        XCTAssertEqual(two.frame(of: "c")?.minX, 0)
        XCTAssertEqual(try XCTUnwrap(two.frame(of: "c")).minY, try XCTUnwrap(two.frame(of: "a")).maxY + SpotTokens.hubTileGap)
        XCTAssertEqual(layout(["a"], width: 230).frame(of: "a")?.width, SpotTokens.hubTile)
    }

    func testARowIsAsHighAsItsTileWithTheMostLines() throws {
        let grid = layout(["a", "b", "c"], width: 300, long: ["b"])
        XCTAssertEqual(grid.frame(of: "a")?.height, grid.frame(of: "b")?.height)
        XCTAssertEqual(try XCTUnwrap(grid.frame(of: "a")).height, try XCTUnwrap(grid.frame(of: "c")).height + words.line)
    }

    func testARowOfNamesAloneKeepsNoRoomForALineOrAFoot() throws {
        let grid = layout(["a", "b", "c", "d", "e", "f"], width: 300, bare: ["a", "b", "e", "f"], footed: ["e"])
        let named = try XCTUnwrap(grid.frame(of: "a")).height
        XCTAssertEqual(try XCTUnwrap(grid.frame(of: "c")).height, named + SpotTokens.hubRowGap + words.line)
        XCTAssertEqual(try XCTUnwrap(grid.frame(of: "f")).height, named + SpotTokens.hubTileInset + words.line + 2 * SpotTokens.hubRowGap)
    }

    func testThePartsOfATileStackWithNoOverlapAndFillItsHeight() {
        for (lines, hasFoot) in [(0, false), (1, true), (2, true)] {
            let height = TileParts.height(tileWidth: 124, lines: lines, hasFoot: hasFoot, words: words)
            let parts = TileParts(card: .wide, in: CGSize(width: 124, height: height), words: words)
            XCTAssertEqual(parts.card.rect.minX, SpotTokens.hubTileInset, accuracy: 0.01)
            XCTAssertGreaterThan(parts.name.minY, parts.card.rect.maxY)
            XCTAssertLessThanOrEqual(parts.name.maxY, height)
            guard hasFoot else { continue }
            XCTAssertEqual(parts.foot.maxY, height)
            XCTAssertGreaterThan(parts.caption.minY, parts.name.maxY)
            XCTAssertGreaterThanOrEqual(parts.caption.height, CGFloat(lines) * words.line)
            XCTAssertLessThan(parts.caption.maxY, parts.foot.minY)
        }
    }

    func testATileOfYoursShowsItsNameAloneAndItsHintSaysTheRest() async throws {
        try script("alpha", toml: "title = 'Alpha'\ndetail = 'Counts the days'", "")
        await model.reload()
        model.openHub()

        var item = try XCTUnwrap(model.hub.items.first { $0.id == "alpha" })
        item.attention = .permission
        item.panel = .off
        let tile = try XCTUnwrap(Tile(item, card: nil))

        XCTAssertNil(tile.caption)
        XCTAssertFalse(tile.hasFoot)
        XCTAssertEqual(tile.standing, .offPanel)
        XCTAssertEqual(tile.hint, "Counts the days\nNeeds permission\nOff panel")
        XCTAssertEqual(tile.spoken, "Counts the days, Needs permission, Off panel")
    }

    func testAPointAndABandFindTheirTilesAndTheHeightHoldsThemAll() throws {
        let ids = (0..<40).map { "tile\($0)" }
        let grid = layout(ids, width: 300)
        let frame = try XCTUnwrap(grid.frame(of: "tile20"))
        XCTAssertEqual(grid.tile(at: CGPoint(x: frame.midX, y: frame.midY)), "tile20")
        XCTAssertNil(grid.tile(at: CGPoint(x: frame.midX, y: frame.maxY + 1)))
        XCTAssertEqual(grid.tiles(in: frame.minY...frame.maxY), ["tile20", "tile21"])
        XCTAssertEqual(grid.height, grid.frame(of: "tile39")?.maxY)
        XCTAssertEqual(grid.head(of: "one"), CGRect(x: 0, y: 0, width: 300, height: 20))
    }

    func testASectionWithNoHeadStartsWithItsTiles() {
        XCTAssertEqual(layout(["a"], width: 300, head: 0).frame(of: "a")?.minY, 0)
    }

    func testTheHubKeepsATileForEachSpotThatHoldsWhatTheTileShows() async throws {
        try script("alpha", toml: "title = 'Alpha'", "")
        await model.reload()
        model.openHub()
        try await wait("the Store lists its spot", until: { self.model.hub.store.count == 1 })
        model.show(tab: .store)

        let tile = try XCTUnwrap(model.hub.tiles.flatMap(\.tiles).first)
        XCTAssertEqual(tile.title, "Clock")
        XCTAssertEqual(tile.line, "Tells the time")
        XCTAssertEqual(tile.caption, "Tells the time")
        XCTAssertTrue(tile.hasFoot)
        XCTAssertEqual(tile.mark, .get)
        XCTAssertEqual(tile.spoken, "Tells the time, Get")
        XCTAssertEqual(tile.card?.state.title, "Clock")
        XCTAssertEqual(tile.size, tile.card?.size)
    }

    func testTheHintOfAMarkedTileNamesItsLevel() async throws {
        try "#!/bin/sh\necho one\n".writeScript(to: storeCopy.appendingPathComponent("taxes.spot/taxes.sh"), toml: "title = 'Taxes'\ndetail = 'Sends your trades'\nfiles = ['/tmp/openspot-taxes']\n[uses.network]\n\"api.example.com\" = \"Uploads your trades.\"")
        try keepStore()
        await model.reload()
        model.openHub()
        try await wait("the Store lists both spots", until: { self.model.hub.store.count == 2 })
        model.show(tab: .store)

        let tiles = model.hub.tiles.flatMap(\.tiles)
        let taxes = try XCTUnwrap(tiles.first { $0.title == "Taxes" })
        let clock = try XCTUnwrap(tiles.first { $0.title == "Clock" })
        XCTAssertEqual(taxes.level, .sharesYourData)
        XCTAssertEqual(taxes.hint, [SpotLevel.sharesYourData.title, taxes.note].compactMap(\.self).joined(separator: "\n"))
        XCTAssertEqual(clock.hint, clock.note)
    }

    func testTheHintOfAnInstalledTileSaysSo() async throws {
        try FileManager.default.createDirectory(at: spots, withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: storeCopy.appendingPathComponent("clock.spot"), to: spots.appendingPathComponent("clock.spot"))
        await model.reload()
        model.openHub()
        try await wait("the Store lists its spot", until: { self.model.hub.store.count == 1 })
        model.show(tab: .store)

        let clock = try XCTUnwrap(model.hub.tiles.flatMap(\.tiles).first)
        XCTAssertEqual(clock.mark, .installed)
        XCTAssertEqual(clock.hint?.components(separatedBy: "\n").first, HubMark.installed.title)
    }

    func testTheCardOfATileStandsOnThePanelOffItOrNowhere() throws {
        let spot = Spot(id: "plain", name: "Plain", url: try temporaryFolder().appendingPathComponent("plain.sh"))
        var item = HubListItem(id: "plain", kind: .spot(spot), title: "Plain", line: "")
        XCTAssertEqual(item.cardStanding, .noCard)
        item.panel = .on
        XCTAssertEqual(item.cardStanding, .onPanel)
        item.panel = .off
        XCTAssertEqual(item.cardStanding, .offPanel)
        item.isOff = true
        XCTAssertEqual(item.cardStanding, .off)
        XCTAssertNil(HubListItem(id: "plain", kind: .store(spot), title: "Plain", line: "").cardStanding)
    }

    func testAMarkThatAsksForALookHasAToneAndOneThatOnlyTellsHasNone() {
        XCTAssertEqual(HubMark.update.tone, .news)
        XCTAssertEqual(HubMark.changed.tone, .news)
        XCTAssertEqual(HubMark.running.tone, .alive)
        for mark in [HubMark.get, .installed, .off] {
            XCTAssertNil(mark.tone)
            XCTAssertNil(mark.symbol)
        }
    }

    func testAPageOfSettingsHasNoTile() {
        XCTAssertNil(Tile(HubListItem(id: "general", kind: .page(.general), title: "General", line: ""), card: nil))
    }

    func testAFoldedGroupKeepsItsHeadAndNoTiles() async throws {
        try script("alpha", toml: "title = 'Alpha'", "")
        await model.reload()
        model.openHub()
        let group = try XCTUnwrap(model.hub.groups.first)

        model.fold(group.id)

        XCTAssertEqual(model.hub.tiles.first?.head.title, group.title)
        XCTAssertEqual(model.hub.tiles.first?.tiles, [])
    }

    func testATileScrolledOutOfTheWindowHasNoPlaceInIt() async throws {
        try script("alpha", toml: "title = 'Alpha'", "")
        await model.reload()
        model.openHub()
        model.show(layout: .icon)
        model.hub.keep(bounds: CGRect(x: 0, y: 0, width: 900, height: 600))
        model.hub.keep(grid: layout(["alpha"], width: 300))

        var origin = CGPoint(x: 10, y: 40)
        model.hub.keep(gridOrigin: { origin })
        XCTAssertNotNil(model.hub.rect(ofRow: "alpha"))
        origin = CGPoint(x: 10, y: -900)
        XCTAssertNil(model.hub.rect(ofRow: "alpha"))
    }

    func testAHiddenListHasNoTileAtAPoint() async throws {
        try script("alpha", toml: "title = 'Alpha'", "")
        await model.reload()
        model.openHub()
        model.show(layout: .icon)
        model.hub.keep(grid: layout(["alpha"], width: 300))
        XCTAssertNotNil(model.hub.frame(inWindowOf: "alpha"))
        XCTAssertNotNil(model.hub.row(atWindow: CGPoint(x: 5, y: 60)))

        model.showList(false)

        XCTAssertNil(model.hub.frame(inWindowOf: "alpha"))
        XCTAssertNil(model.hub.row(atWindow: CGPoint(x: 5, y: 60)))
    }

    func testAPickTellsNoReaderOfTheTiles() async throws {
        try script("alpha", toml: "title = 'Alpha'", "")
        try script("beta", toml: "title = 'Beta'", "")
        await model.reload()
        model.openHub()
        let told = Told()
        withObservationTracking { _ = model.hub.tiles } onChange: { told.count += 1 }

        model.pick("beta")
        model.pick("alpha")

        XCTAssertEqual(told.count, 0)
    }

    func testAScrollStepInsideTheSameRowsChangesNoTile() {
        var band = TileBand()
        XCTAssertEqual(band.take(["a", "b"]), .init(entered: ["a", "b"], left: []))
        XCTAssertNil(band.take(["a", "b"]))
    }

    func testAScrollStepNamesOnlyTheTilesThatEnterOrLeave() {
        var band = TileBand()
        _ = band.take(["a", "b", "c", "d"])
        XCTAssertEqual(band.take(["c", "d", "e", "f"]), .init(entered: ["e", "f"], left: ["a", "b"]))
        XCTAssertEqual(band.ids, ["c", "d", "e", "f"])
    }

    func testPrintsOverTheLimitLoseOnlyTheTilesFarFromTheView() {
        var prints = TileCache<String, Int>(limit: 30, bytes: { $0 })
        prints.keep(10, of: "far", sparing: ["far"])
        prints.keep(10, of: "a", sparing: ["far", "a"])
        prints.keep(10, of: "b", sparing: ["a", "b"])
        XCTAssertNotNil(prints["far"])

        prints.keep(10, of: "c", sparing: ["a", "b", "c"])

        XCTAssertNil(prints["far"])
        XCTAssertNotNil(prints["a"])
        XCTAssertNotNil(prints["b"])
        XCTAssertNotNil(prints["c"])
    }

    func testAPrintDrawnAgainCountsOnce() {
        var prints = TileCache<String, Int>(limit: 30, bytes: { $0 })
        prints.keep(10, of: "b", sparing: [])
        for _ in 0..<5 { prints.keep(20, of: "a", sparing: ["a"]) }
        XCTAssertNotNil(prints["b"])
    }

    private final class Told: @unchecked Sendable {
        var count = 0
    }

    func testEachTileRestsOnWholePoints() {
        let tiles = (0..<7).map { TileLayout.Entry(id: "\($0)", line: 10) }
        for width: CGFloat in [412, 500.5, 593, 640] {
            let grid = TileLayout(sections: [.init(id: "a", head: 20.3, tiles: tiles)], width: width, words: .init(title: 16, line: 14))
            for tile in 0..<7 {
                let frame = grid.frame(of: "\(tile)") ?? .null
                XCTAssertEqual(frame, frame.integral, "\(width)")
            }
        }
    }
}
