import XCTest
@testable import OpenspotCore

@MainActor
final class HubDetailsTests: PanelCase {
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

        XCTAssertEqual(model.openPage, .spotOf("beta"))
        try await wait("the about of beta", until: { model.hubStore?.installedPage?.id == "beta" })
        XCTAssertEqual(model.hubStore?.installedPage?.history.author, "Unsigned")
        XCTAssertNotEqual(model.hubStore?.page?.id, "beta")
    }

    func testAStoreSpotShowsItsPageToGetItWithNoLocation() async throws {
        try await openHub()

        model.show(tab: .store)
        model.pick("clock")

        XCTAssertEqual(model.hub.selection.picked, "clock")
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
        XCTAssertEqual(item.place, .onPanel)
        item.own?.standing.hasUpdate = true
        XCTAssertEqual(item.offer, .update)
        item.own?.standing.fix = "Allow…"
        XCTAssertEqual(item.offer, .allow("Allow…"))
        model.setOnPanel(false, of: ["beta"])
        XCTAssertEqual(hub.pickedItem?.offer, .publish(nil))
        XCTAssertEqual(hub.pickedItem?.place, .offPanel)
        model.show(tab: .settings)
        model.pick("openspot:general")
        XCTAssertNil(hub.pickedItem?.offer)
    }

    func testTheHeroStagesTheCardItsPanelNoteOrTheSearchFieldOfASpotThatCannotGoOnThePanel() {
        var answers = Spot(id: "sum", name: "Sum", url: folder)
        XCTAssertEqual(HubPlace(withoutCard: answers).stage(isPaneShown: true), .searchField(.search))
        answers.uses = [.attachment]
        XCTAssertEqual(HubPlace(withoutCard: answers).stage(isPaneShown: true), .searchField(.attachment))
        XCTAssertEqual(HubPlace.offPanel.stage(isPaneShown: true), .card)
        XCTAssertEqual(HubPlace.onPanel.stage(isPaneShown: true), .onPanel)
        XCTAssertEqual(HubPlace.onPanel.stage(isPaneShown: false), .card)
        XCTAssertNil(HubPlace.turnedOff.stage(isPaneShown: true))
    }

    func testAPictureTakesTheStageWhereverTheSpotLives() {
        let picture = URL(fileURLWithPath: "/looks/Paper.jpg")
        for place in [HubPlace.onPanel, .offPanel, .search(.search), .turnedOff] {
            var item = HubOwnSpot(Spot(id: "sum", name: "Sum", url: folder))
            item.standing.place = place
            item.picture = picture

            XCTAssertEqual(item.stage(isPaneShown: true), .picture(picture))
        }
    }

    func testASpotWithNoPlaceAndNoTitledActionWorksInTheBackground() {
        var quiet = Spot(id: "last", name: "Last", url: folder)
        quiet.places = []

        let place = HubPlace(withoutCard: quiet)

        XCTAssertEqual(place, .background)
        XCTAssertNil(place.stage(isPaneShown: true))
        XCTAssertEqual(place.note, "Works in the background. It has no card for the panel.")
    }

    func testOnlyYourOwnSpotSaysThatItHasNoCard() {
        let spot = Spot(id: "sum", name: "Sum", url: folder)
        var own = HubOwnSpot(spot)
        own.standing.place = .search(.search)
        var offered = HubStoreSpot(spot)
        offered.isInstalled = true
        offered.standing = own.standing

        XCTAssertNotNil(HubListItem(id: "sum", kind: .spot(own), title: "Sum", line: "").note)
        XCTAssertNil(HubListItem(id: "sum", kind: .store(offered), title: "Sum", line: "").note)
    }

    func testTheIconOfARowStaysTheSameWhenItsStandingChanges() {
        var own = HubOwnSpot(Spot(id: "sum", name: "Sum", url: folder))
        let before = HubListItem(id: "sum", kind: .spot(own), title: "Sum", line: "")
        own.isRunning = true
        own.standing.hasUpdate = true

        XCTAssertEqual(HubListItem(id: "sum", kind: .spot(own), title: "Sum", line: "").icon, before.icon)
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
        item.own?.isRunning = true
        XCTAssertEqual(item.mark, .running)
        item.own?.standing.hasUpdate = true
        XCTAssertEqual(item.mark, .update)
        item.own?.needsPermission = true
        XCTAssertEqual(item.mark, .needsYou(.permission))
        model.pick("openspot:general")
        XCTAssertNil(hub.pickedItem?.mark)
    }

    func testARowOfSettingsShowsItsPage() async throws {
        try await openHub()
        model.show(tab: .settings)

        model.pick("openspot:general")

        XCTAssertEqual(model.openPage, .general)
    }
}
