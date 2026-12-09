import XCTest
@testable import OpenspotCore

@MainActor
final class ManageSearchTests: PanelCase {
    private var manage: ManageBook {
        model.manage
    }

    func testAKeyBuildsNoMoreRowsThanTheCapsAllowInTheSameSectionsAndShowAllShowsTheRestOfOne() async throws {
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
        let shape = manage.groups.map(\.id)
        let built = manage.meter.rowBuilds
        let cap = SpotTokens.manageSearchPicks

        model.searchManage("alp")

        let shown = manage.groups.map(\.id).filter { $0 != "Settings" }
        XCTAssertEqual(shown, shape.filter(shown.contains))
        let spots = try XCTUnwrap(manage.groups.first { $0.id == "" })
        XCTAssertEqual(spots.items.count, cap)
        XCTAssertEqual(spots.showAll, "Show All 12")
        let settings = try XCTUnwrap(manage.groups.first { $0.id == "Settings" })
        XCTAssertEqual(settings.items.count, cap)
        XCTAssertNotNil(settings.showAll)
        XCTAssertEqual(manage.groups.last?.id, "Settings")
        XCTAssertLessThanOrEqual(manage.meter.rowBuilds - built, cap)
        XCTAssertLessThanOrEqual(manage.items.count, manage.groups.count * cap)
        model.showAll(in: "")
        XCTAssertEqual(manage.groups.first { $0.id == "" }?.items.count, 12)
        XCTAssertNil(manage.groups.first { $0.id == "" }?.showAll)
        model.searchManage("alpi")
        XCTAssertEqual(manage.groups.first { $0.id == "" }?.items.count, cap)
    }

    func testAKeyWritesNothingButTheListState() async throws {
        for name in ["alpha", "alps", "beta"] {
            try script(name, toml: "title = '\(name.capitalized)'", "")
        }
        await model.reload()
        model.arrange()
        model.pick("beta")
        let shelves = manage.meter.shelves
        let loads = manage.meter.pageLoads
        nonisolated(unsafe) var told: [String] = []
        withObservationTracking { _ = manage.overview } onChange: { told.append("overview") }
        withObservationTracking { _ = manage.updateCount } onChange: { told.append("updateCount") }
        withObservationTracking { _ = manage.picked } onChange: { told.append("picked") }
        withObservationTracking { _ = manage.pickedItem } onChange: { told.append("pickedItem") }
        withObservationTracking { _ = manage.choice } onChange: { told.append("choice") }
        withObservationTracking { _ = manage.chosen } onChange: { told.append("chosen") }
        withObservationTracking { _ = manage.opened } onChange: { told.append("opened") }
        withObservationTracking { _ = manage.isAboutOpen } onChange: { told.append("isAboutOpen") }
        withObservationTracking { _ = model.settingsBook.page } onChange: { told.append("page") }

        for typed in ["a", "al", "alps"] {
            model.searchManage(typed)
        }

        XCTAssertEqual(told, [])
        XCTAssertEqual(manage.meter.shelves, shelves)
        XCTAssertEqual(manage.meter.pageLoads, loads)
        XCTAssertEqual(manage.items.filter(\.isYours).map(\.id), ["alps"])
    }

    func testASecondLetterTellsNoReaderOfWhetherTheLibrarySearches() async throws {
        try script("alpha", toml: "title = 'Alpha'", "")
        await model.reload()
        model.arrange()
        model.searchManage("a")
        XCTAssertTrue(manage.isSearching)
        nonisolated(unsafe) var told: [String] = []
        withObservationTracking { _ = manage.isSearching } onChange: { told.append("isSearching") }
        withObservationTracking { _ = manage.shownLayout } onChange: { told.append("shownLayout") }

        model.searchManage("al")

        XCTAssertEqual(told, [])
        model.searchManage("")
        XCTAssertFalse(manage.isSearching)
        XCTAssertEqual(told, ["isSearching", "shownLayout"])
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

        var library: [[String]] = []
        for query in queries {
            model.searchManage(query)
            library.append(manage.items.filter(\.isYours).map(\.id))
        }

        XCTAssertEqual(panel[0], ["words"])
        XCTAssertEqual(panel[2], ["notes", "keynote"])
        XCTAssertEqual(panel[3], ["minutes"])
        XCTAssertEqual(library, panel)
    }
}
