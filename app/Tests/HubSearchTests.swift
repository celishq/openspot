import XCTest
@testable import OpenspotCore

@MainActor
final class HubSearchTests: PanelCase {
    private var hub: HubBook {
        model.hub
    }

    func testAKeyBuildsNoMoreRowsThanTheCapsAllowInTheSameSectionsAndShowAllShowsTheRestOfOne() async throws {
        let meter = HubMeter()
        try await HubMeter.$meter.withValue(meter) {
            takeCalls()
            let fields = (1...12).map { "f\($0) = { type = 'text', title = 'Alpine field \($0)' }" }.joined(separator: "\n")
            for number in 1...12 {
                try script("alp\(number)", toml: "title = 'Alpine \(number)'" + (number == 1 ? "\n[settings]\n\(fields)" : ""), "")
            }
            try script("beta", toml: "title = 'Beta'", "")
            await model.reload()
            model.openHub()
            await model.settingsBook.read()
            model.show(grouping: .none)
            let shape = hub.groups.map(\.id)
            let built = meter.rowBuilds
            let cap = SpotTokens.hubSearchPicks

            model.searchHub("alp")

            let shown = hub.groups.map(\.id).filter { $0 != "Settings" }
            XCTAssertEqual(shown, shape.filter(shown.contains))
            let spots = try XCTUnwrap(hub.groups.first { $0.id == "" })
            XCTAssertEqual(spots.items.count, cap)
            XCTAssertEqual(spots.showAll, "Show All 12")
            XCTAssertLessThanOrEqual(meter.rowBuilds - built, cap)
            XCTAssertLessThanOrEqual(hub.items.count, hub.groups.count * cap)
            model.showAll(in: "")
            XCTAssertEqual(hub.groups.first { $0.id == "" }?.items.count, 12)
            XCTAssertNil(hub.groups.first { $0.id == "" }?.showAll)
            model.searchHub("alpi")
            XCTAssertEqual(hub.groups.first { $0.id == "" }?.items.count, cap)
            model.show(tab: .settings)
            let settings = try XCTUnwrap(hub.groups.first { $0.id == "Settings" })
            XCTAssertEqual(settings.items.count, cap)
            XCTAssertNotNil(settings.showAll)
            XCTAssertEqual(hub.groups.last?.id, "Settings")
        }
    }

    func testAKeyWritesNothingButTheListState() async throws {
        let meter = HubMeter()
        try await HubMeter.$meter.withValue(meter) {
            for name in ["alpha", "alps", "beta"] {
                try script(name, toml: "title = '\(name.capitalized)'", "")
            }
            await model.reload()
            model.openHub()
            model.pick("beta")
            let shelves = meter.shelves
            let loads = meter.pageLoads
            nonisolated(unsafe) var told: [String] = []
            withObservationTracking { _ = hub.overview } onChange: { told.append("overview") }
            withObservationTracking { _ = hub.updateCount } onChange: { told.append("updateCount") }
            withObservationTracking { _ = hub.picked } onChange: { told.append("picked") }
            withObservationTracking { _ = hub.pickedItem } onChange: { told.append("pickedItem") }
            withObservationTracking { _ = hub.choice } onChange: { told.append("choice") }
            withObservationTracking { _ = hub.chosen } onChange: { told.append("chosen") }
            withObservationTracking { _ = model.settingsBook.page } onChange: { told.append("page") }

            for typed in ["a", "al", "alps"] {
                model.searchHub(typed)
            }

            XCTAssertEqual(told, [])
            XCTAssertEqual(meter.shelves, shelves)
            XCTAssertEqual(meter.pageLoads, loads)
            XCTAssertEqual(hub.items.filter(\.isYours).map(\.id), ["alps"])
        }
    }

    func testASecondLetterTellsNoReaderOfWhetherTheHubSearches() async throws {
        try script("alpha", toml: "title = 'Alpha'", "")
        await model.reload()
        model.openHub()
        model.searchHub("a")
        XCTAssertTrue(hub.isSearching)
        nonisolated(unsafe) var told: [String] = []
        withObservationTracking { _ = hub.isSearching } onChange: { told.append("isSearching") }
        withObservationTracking { _ = hub.shownLayout } onChange: { told.append("shownLayout") }

        model.searchHub("al")

        XCTAssertEqual(told, [])
        model.searchHub("")
        XCTAssertFalse(hub.isSearching)
        XCTAssertEqual(told.sorted(), ["isSearching", "shownLayout"])
    }

    func testThePanelAndTheHubFindTheSameSpotsInTheSameOrder() async throws {
        try script("words", toml: "title = 'Word Count'", "")
        try script("keynote", toml: "title = 'Keynote'", "")
        try script("notes", toml: "title = 'Notes'", "")
        try script("minutes", toml: "title = 'Ten Minutes'\nkeywords = ['timer']", "")
        try script("wave", toml: "title = 'Sound Wave'", "")
        await model.reload()
        let queries = ["count word", "wc", "note", "timer", "w"]
        model.isShown = true
        model.panelWillShow()
        var panel: [[String]] = []
        for query in queries {
            model.query = query
            panel.append(model.visible.filter { $0.item == nil }.map(\.id))
        }
        model.query = ""
        model.openHub()
        model.show(grouping: .none)

        var listed: [[String]] = []
        for query in queries {
            model.searchHub(query)
            listed.append(hub.items.filter(\.isYours).map(\.id))
        }

        XCTAssertEqual(panel[0], ["words"])
        XCTAssertEqual(panel[2], ["notes", "keynote"])
        XCTAssertEqual(panel[3], ["minutes"])
        XCTAssertEqual(listed, panel)
    }
}
