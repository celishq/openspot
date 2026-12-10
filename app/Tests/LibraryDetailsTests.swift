import XCTest
@testable import OpenspotCore

@MainActor
final class LibraryDetailsTests: PanelCase {
    private var library: LibraryBook {
        model.library
    }

    private var shop: URL {
        folder.appendingPathComponent("store", isDirectory: true)
    }

    override var environment: [String: String] {
        super.environment.merging(["OPENSPOT_STORE": shop.path]) { _, new in new }
    }

    override func setUpFolder() throws {
        try "#!/bin/sh\necho one\n".writeScript(to: shop.appendingPathComponent("clock.spot/clock.sh"), toml: "title = 'Clock'\ndetail = 'Tells the time'")
    }

    private func arrange() async throws {
        try script("alpha", toml: "title = 'Alpha'", "")
        try script("beta", toml: "title = 'Beta'", "")
        await model.reload()
        model.arrange()
        try await wait("the store lists clock", until: { !library.store.isEmpty })
    }

    func testYourSpotsPageLoadsItsAboutAtOnce() async throws {
        try await arrange()

        model.pick("beta")

        XCTAssertEqual(model.settingsBook.page, .spotOf("beta"))
        try await wait("the about of beta", until: { model.libraryStore?.about?.id == "beta" })
        XCTAssertEqual(model.libraryStore?.about?.storeFacts.author, "Unsigned")
        XCTAssertNotEqual(model.libraryStore?.page?.id, "beta")
    }

    func testAStoreSpotShowsItsPageToGetItWithNoLocation() async throws {
        try await arrange()

        model.show(tab: .store)
        model.pick("clock")

        try await wait("the page of clock", until: { model.libraryStore?.page?.id == "clock" })
    }

    func testAStoreSpotYouDontHaveOffersGetAndYourSpotOffersUpdateOnlyWhenOneWaits() async throws {
        try await arrange()
        model.show(tab: .store)
        model.pick("clock")
        XCTAssertEqual(library.pickedItem?.offer, .get)

        model.show(tab: .library)
        model.pick("beta")
        var item = try XCTUnwrap(library.pickedItem)
        XCTAssertNil(item.offer)
        XCTAssertEqual(item.panelAct?.title, "Remove from Panel")
        item.standing.hasUpdate = true
        XCTAssertEqual(item.offer, .update)
        item.standing.fix = "Allow…"
        XCTAssertEqual(item.offer, .allow("Allow…"))
        model.setOnPanel(false, of: ["beta"])
        XCTAssertNil(library.pickedItem?.offer)
        XCTAssertEqual(library.pickedItem?.panelAct, .add)
        model.pick("openspot:general")
        XCTAssertNil(library.pickedItem?.offer)
    }

    func testTheHeroStagesTheCardItsPanelNoteOrTheSearchFieldOfASpotThatCannotGoOnThePanel() {
        var answers = Spot(id: "sum", name: "Sum", url: folder)
        var item = LibraryListItem(id: "sum", kind: .spot(answers), title: "Sum", line: "")
        XCTAssertEqual(item.stage, .searchField(.search))
        answers.uses = [.attachment]
        XCTAssertEqual(LibraryListItem(id: "sum", kind: .spot(answers), title: "Sum", line: "").stage, .searchField(.attachment))
        item.panel = .off
        XCTAssertEqual(item.stage, .card)
        item.panel = .on
        XCTAssertEqual(item.stage, .onPanel)
        XCTAssertEqual(item.stage(isPaneShown: true), .onPanel)
        XCTAssertEqual(item.stage(isPaneShown: false), .card)
        XCTAssertEqual(LibraryListItem(id: "clock", kind: .store(answers), title: "Clock", line: "").stage, .card)
    }

    func testARowShowsAtMostOneMarkWithNeedsYouBeforeAnUpdateBeforeARun() async throws {
        try await arrange()
        model.show(tab: .store)
        model.pick("clock")
        XCTAssertEqual(library.pickedItem?.mark, .get)

        model.show(tab: .library)
        model.pick("beta")
        var item = try XCTUnwrap(library.pickedItem)
        XCTAssertNil(item.mark)
        item.isRunning = true
        XCTAssertEqual(item.mark, .running)
        item.standing.hasUpdate = true
        XCTAssertEqual(item.mark, .update)
        item.needsYou = true
        XCTAssertEqual(item.mark, .needsYou)
        model.pick("openspot:general")
        XCTAssertNil(library.pickedItem?.mark)
    }

    func testAnOpenspotSpotShowsItsPageAndLivesInOpenspot() async throws {
        try await arrange()

        model.pick("openspot:general")

        XCTAssertEqual(model.settingsBook.page, .general)
        XCTAssertEqual(library.pickedItem?.location, .openspot)
    }

    func testASpotShowsItsSettingsWithItsAboutAndAStoreSpotShowsItsPage() async throws {
        try await arrange()

        model.pick("beta")

        XCTAssertEqual(model.settingsBook.page, .spotOf("beta"))
        try await wait("the about of beta", until: { model.libraryStore?.about?.id == "beta" })
        model.show(tab: .store)
        model.pick("clock")
        try await wait("the page of clock", until: { model.libraryStore?.page?.id == "clock" })
    }
}
