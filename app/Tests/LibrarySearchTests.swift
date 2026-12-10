import XCTest
@testable import OpenspotCore

@MainActor
final class LibrarySearchTests: PanelCase {
    private var library: LibraryBook {
        model.library
    }

    func testAKeyBuildsNoMoreRowsThanTheCapsAllowInTheSameSectionsAndShowAllShowsTheRestOfOne() async throws {
        let meter = LibraryMeter()
        try await LibraryMeter.$meter.withValue(meter) {
            takeCalls()
            let fields = (1...12).map { "f\($0) = { type = 'text', title = 'Alpine field \($0)' }" }.joined(separator: "\n")
            for number in 1...12 {
                try script("alp\(number)", toml: "title = 'Alpine \(number)'" + (number == 1 ? "\n[settings]\n\(fields)" : ""), "")
            }
            try script("beta", toml: "title = 'Beta'", "")
            await model.reload()
            model.arrange()
            await model.settingsBook.read()
            model.show(grouping: .none)
            let shape = library.groups.map(\.id)
            let built = meter.rowBuilds
            let cap = SpotTokens.librarySearchPicks

            model.searchLibrary("alp")

            let shown = library.groups.map(\.id).filter { $0 != "Settings" }
            XCTAssertEqual(shown, shape.filter(shown.contains))
            let spots = try XCTUnwrap(library.groups.first { $0.id == "" })
            XCTAssertEqual(spots.items.count, cap)
            XCTAssertEqual(spots.showAll, "Show All 12")
            let settings = try XCTUnwrap(library.groups.first { $0.id == "Settings" })
            XCTAssertEqual(settings.items.count, cap)
            XCTAssertNotNil(settings.showAll)
            XCTAssertEqual(library.groups.last?.id, "Settings")
            XCTAssertLessThanOrEqual(meter.rowBuilds - built, cap)
            XCTAssertLessThanOrEqual(library.items.count, library.groups.count * cap)
            model.showAll(in: "")
            XCTAssertEqual(library.groups.first { $0.id == "" }?.items.count, 12)
            XCTAssertNil(library.groups.first { $0.id == "" }?.showAll)
            model.searchLibrary("alpi")
            XCTAssertEqual(library.groups.first { $0.id == "" }?.items.count, cap)
        }
    }

    func testAKeyWritesNothingButTheListState() async throws {
        let meter = LibraryMeter()
        try await LibraryMeter.$meter.withValue(meter) {
            for name in ["alpha", "alps", "beta"] {
                try script(name, toml: "title = '\(name.capitalized)'", "")
            }
            await model.reload()
            model.arrange()
            model.pick("beta")
            let shelves = meter.shelves
            let loads = meter.pageLoads
            nonisolated(unsafe) var told: [String] = []
            withObservationTracking { _ = library.overview } onChange: { told.append("overview") }
            withObservationTracking { _ = library.updateCount } onChange: { told.append("updateCount") }
            withObservationTracking { _ = library.picked } onChange: { told.append("picked") }
            withObservationTracking { _ = library.pickedItem } onChange: { told.append("pickedItem") }
            withObservationTracking { _ = library.choice } onChange: { told.append("choice") }
            withObservationTracking { _ = library.chosen } onChange: { told.append("chosen") }
            withObservationTracking { _ = model.settingsBook.page } onChange: { told.append("page") }

            for typed in ["a", "al", "alps"] {
                model.searchLibrary(typed)
            }

            XCTAssertEqual(told, [])
            XCTAssertEqual(meter.shelves, shelves)
            XCTAssertEqual(meter.pageLoads, loads)
            XCTAssertEqual(library.items.filter(\.isYours).map(\.id), ["alps"])
        }
    }

    func testASecondLetterTellsNoReaderOfWhetherTheLibrarySearches() async throws {
        try script("alpha", toml: "title = 'Alpha'", "")
        await model.reload()
        model.arrange()
        model.searchLibrary("a")
        XCTAssertTrue(library.isSearching)
        nonisolated(unsafe) var told: [String] = []
        withObservationTracking { _ = library.isSearching } onChange: { told.append("isSearching") }
        withObservationTracking { _ = library.shownLayout } onChange: { told.append("shownLayout") }

        model.searchLibrary("al")

        XCTAssertEqual(told, [])
        model.searchLibrary("")
        XCTAssertFalse(library.isSearching)
        XCTAssertEqual(told.sorted(), ["isSearching", "shownLayout"])
    }

    func testThePanelAndTheLibraryFindTheSameSpotsInTheSameOrder() async throws {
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
        model.arrange()
        model.show(grouping: .none)

        var listed: [[String]] = []
        for query in queries {
            model.searchLibrary(query)
            listed.append(library.items.filter(\.isYours).map(\.id))
        }

        XCTAssertEqual(panel[0], ["words"])
        XCTAssertEqual(panel[2], ["notes", "keynote"])
        XCTAssertEqual(panel[3], ["minutes"])
        XCTAssertEqual(listed, panel)
    }
}
