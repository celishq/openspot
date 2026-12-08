import XCTest
@testable import OpenspotCore

@MainActor
final class ManageInspectorTests: PanelCase {
    private var manage: ManageBook {
        model.manage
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
        try await wait("the store lists clock", until: { !manage.store.isEmpty })
    }

    private func fact(_ name: String) -> String? {
        manage.pickedItem?.facts.first { $0.name == name }?.value
    }

    func testAnInstalledSpotsAboutAddsOnlyItsLocationToWhatItsStorePageSays() async throws {
        try await arrange()

        model.pick("beta")

        XCTAssertEqual(model.settingsBook.page, .spotOf("beta"))
        XCTAssertEqual(manage.pickedItem?.facts.map(\.name), ["Location"])
        XCTAssertEqual(fact("Location"), "Your Spots")
    }

    func testAStoreSpotShowsItsPageToGetItWithItsLocation() async throws {
        try await arrange()

        model.pick("clock")

        XCTAssertEqual(fact("Location"), "Openspot Store")
        XCTAssertNil(fact("On the Panel"))
        try await wait("the page of clock", until: { model.arrangeStore?.page?.id == "clock" })
    }

    func testAStoreSpotYouDontHaveOffersGetAndYourSpotOffersUpdateOnlyWhenOneWaits() async throws {
        try await arrange()
        model.pick("clock")
        XCTAssertEqual(manage.pickedItem?.offer, .get)

        model.pick("beta")
        var item = try XCTUnwrap(manage.pickedItem)
        XCTAssertNil(item.offer)
        item.fix = "Allow…"
        XCTAssertEqual(item.offer, .allow("Allow…"))
        item.hasUpdate = true
        XCTAssertEqual(item.offer, .update)
        model.pick("openspot:general")
        XCTAssertNil(manage.pickedItem?.offer)
    }

    func testARowShowsAtMostOneMarkWithNeedsYouBeforeAnUpdateBeforeARun() async throws {
        try await arrange()
        model.pick("clock")
        XCTAssertEqual(manage.pickedItem?.mark, .get)

        model.pick("beta")
        var item = try XCTUnwrap(manage.pickedItem)
        XCTAssertNil(item.mark)
        item.isRunning = true
        XCTAssertEqual(item.mark, .running)
        item.hasUpdate = true
        XCTAssertEqual(item.mark, .update)
        item.needsYou = true
        XCTAssertEqual(item.mark, .needsYou)
        model.pick("openspot:general")
        XCTAssertNil(manage.pickedItem?.mark)
    }

    func testAnOpenspotSpotShowsItsPageAndLivesInOpenspot() async throws {
        try await arrange()

        model.pick("openspot:general")

        XCTAssertEqual(model.settingsBook.page, .general)
        XCTAssertEqual(fact("Location"), "Openspot")
        XCTAssertNil(fact("Size"))
    }

    func testASpotShowsItsSettingsWithItsAboutFoldedAndAStoreSpotShowsItsAboutOpen() async throws {
        try await arrange()

        model.pick("beta")

        XCTAssertNil(manage.opened)
        XCTAssertFalse(manage.isAboutOpen)
        model.toggleAbout()
        XCTAssertTrue(manage.isAboutOpen)
        XCTAssertEqual(model.settingsBook.page, .spotOf("beta"))
        try await wait("the store page of beta", until: { model.arrangeStore?.page?.id == "beta" })
        model.pick("clock")
        XCTAssertTrue(manage.isAboutOpen)
        model.pick("openspot:general")
        XCTAssertFalse(manage.isAboutOpen)
        model.toggleAbout()
        XCTAssertFalse(manage.isAboutOpen)
    }

    func testADoubleClickOpensTheFullPageAndBackReturnsToTheList() async throws {
        try await arrange()

        model.openItem("beta")

        XCTAssertEqual(manage.opened, "beta")
        XCTAssertEqual(manage.picked, "beta")
        XCTAssertFalse(manage.showsInspector)
        model.closeItem()
        XCTAssertNil(manage.opened)
        XCTAssertTrue(manage.showsInspector)
    }

    func testCommandShiftPHidesTheInspectorAndShowsItAgain() async throws {
        try await arrange()
        let key = ActionKey(name: "p", isCommand: true, isShift: true)

        XCTAssertTrue(model.handleKey(key))
        XCTAssertFalse(manage.showsInspector)
        XCTAssertTrue(model.handleKey(key))
        XCTAssertTrue(manage.showsInspector)
    }

    func testOnlyAStoreSpotYouDontHaveShowsAPreviewInItsAbout() async throws {
        try await arrange()

        model.pick("clock")
        XCTAssertEqual(manage.pickedItem?.hasPreview, true)
        model.pick("beta")
        XCTAssertEqual(manage.pickedItem?.hasPreview, false)
    }
}
