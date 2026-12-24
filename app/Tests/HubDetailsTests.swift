import XCTest
@testable import OpenspotCore

@MainActor
final class HubDetailsTests: PanelCase {
    private var hub: HubBook {
        model.hub
    }

    override func setUpFolder() throws {
        try "#!/bin/sh\necho one\n".writeScript(to: storeCopy.appendingPathComponent("clock.spot/clock.sh"), toml: "title = 'Clock'\ndetail = 'Tells the time'")
        try keepStore()
    }

    private func openHub() async throws {
        try script("alpha", toml: "title = 'Alpha'", "")
        try script("beta", toml: "title = 'Beta'", "")
        await model.reload()
        model.openHub()
        try await wait("the store lists clock", until: { !hub.store.isEmpty })
    }

    func testYourSpotsPageLoadsItsAboutAtOnce() async throws {
        try await openHub()

        model.pick("beta")

        XCTAssertEqual(model.settingsBook.page, .spotOf("beta"))
        try await wait("the about of beta", until: { model.hubStore?.installedPage?.id == "beta" })
        XCTAssertEqual(model.hubStore?.installedPage?.history.author, "Unsigned")
        XCTAssertNotEqual(model.hubStore?.page?.id, "beta")
    }

    func testAStoreSpotShowsItsPageToGetItWithNoLocation() async throws {
        try await openHub()

        model.show(tab: .store)
        model.pick("clock")

        try await wait("the page of clock", until: { model.hubStore?.page?.id == "clock" })
    }

    func testAStoreSpotYouDontHaveOffersGetAndYourSpotOffersUpdateOnlyWhenOneWaits() async throws {
        try await openHub()
        model.show(tab: .store)
        model.pick("clock")
        XCTAssertEqual(hub.pickedItem?.offer, .get)

        model.show(tab: .spots)
        model.pick("beta")
        var item = try XCTUnwrap(hub.pickedItem)
        XCTAssertEqual(item.offer, .publish(nil))
        XCTAssertEqual(item.panelAct?.title, "Remove from Panel")
        item.standing.hasUpdate = true
        XCTAssertEqual(item.offer, .update)
        item.standing.fix = "Allow…"
        XCTAssertEqual(item.offer, .allow("Allow…"))
        model.setOnPanel(false, of: ["beta"])
        XCTAssertEqual(hub.pickedItem?.offer, .publish(nil))
        XCTAssertEqual(hub.pickedItem?.panelAct, .add)
        model.show(tab: .settings)
        model.pick("openspot:general")
        XCTAssertNil(hub.pickedItem?.offer)
    }

    func testTheHeroStagesTheCardItsPanelNoteOrTheSearchFieldOfASpotThatCannotGoOnThePanel() {
        var answers = Spot(id: "sum", name: "Sum", url: folder)
        var item = HubListItem(id: "sum", kind: .spot(answers), title: "Sum", line: "")
        XCTAssertEqual(item.stage, .searchField(.search))
        answers.uses = [.attachment]
        XCTAssertEqual(HubListItem(id: "sum", kind: .spot(answers), title: "Sum", line: "").stage, .searchField(.attachment))
        item.panel = .off
        XCTAssertEqual(item.stage, .card)
        item.panel = .on
        XCTAssertEqual(item.stage, .onPanel)
        XCTAssertEqual(item.stage(isPaneShown: true), .onPanel)
        XCTAssertEqual(item.stage(isPaneShown: false), .card)
        XCTAssertEqual(HubListItem(id: "clock", kind: .store(answers), title: "Clock", line: "").stage, .card)
    }

    func testAPictureTakesTheStageWhereverTheSpotLivesAndChangesNothingElse() {
        let picture = URL(fileURLWithPath: "/looks/Paper.jpg")
        for panel in [PanelMembership.on, .off, .none] {
            var item = HubListItem(id: "sum", kind: .spot(Spot(id: "sum", name: "Sum", url: folder)), title: "Sum", line: "")
            item.panel = panel
            let plain = item
            item.picture = picture

            XCTAssertEqual(item.stage(isPaneShown: true), .picture(picture))
            XCTAssertEqual(item.stage, plain.stage)
            XCTAssertEqual(item.note, plain.note)
        }
    }

    func testASpotWithNoPlaceAndNoTitledActionWorksInTheBackground() {
        var quiet = Spot(id: "last", name: "Last", url: folder)
        quiet.places = []

        let item = HubListItem(id: "last", kind: .spot(quiet), title: "Last", line: "")

        XCTAssertEqual(item.stage, .background)
        XCTAssertEqual(item.note, "Works in the background. It has no card for the panel.")
    }

    func testARowShowsAtMostOneMarkWithNeedsYouBeforeAnUpdateBeforeARun() async throws {
        try await openHub()
        model.show(tab: .store)
        model.pick("clock")
        XCTAssertEqual(hub.pickedItem?.mark, .get)

        model.show(tab: .spots)
        model.pick("beta")
        var item = try XCTUnwrap(hub.pickedItem)
        XCTAssertNil(item.mark)
        item.isRunning = true
        XCTAssertEqual(item.mark, .running)
        item.standing.hasUpdate = true
        XCTAssertEqual(item.mark, .update)
        item.attention = .permission
        XCTAssertEqual(item.mark, .needsYou(.permission))
        model.pick("openspot:general")
        XCTAssertNil(hub.pickedItem?.mark)
    }

    func testAnOpenspotSpotShowsItsPageAndLivesInOpenspot() async throws {
        try await openHub()
        model.show(tab: .settings)

        model.pick("openspot:general")

        XCTAssertEqual(model.settingsBook.page, .general)
        XCTAssertEqual(hub.pickedItem?.location, .openspot)
    }

    func testASpotShowsItsSettingsWithItsAboutAndAStoreSpotShowsItsPage() async throws {
        try await openHub()

        model.pick("beta")

        XCTAssertEqual(model.settingsBook.page, .spotOf("beta"))
        try await wait("the about of beta", until: { model.hubStore?.installedPage?.id == "beta" })
        model.show(tab: .store)
        model.pick("clock")
        try await wait("the page of clock", until: { model.hubStore?.page?.id == "clock" })
    }
}
