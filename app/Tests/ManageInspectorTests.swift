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

    func testAnInstalledSpotsInformationIsKnownBeforeItsPageLoads() async throws {
        try await arrange()

        model.pick("beta")

        XCTAssertEqual(model.settingsBook.page, .spotOf("beta"))
        XCTAssertNotEqual(model.arrangeStore?.page?.id, "beta")
        XCTAssertEqual(manage.pickedItem?.facts.map(\.name), ["Author", "Location"])
        XCTAssertEqual(fact("Author"), "No one")
        XCTAssertEqual(fact("Location"), "Your Spots")
        XCTAssertEqual(manage.pickedItem?.signedLine, "Not signed: no one vouches for this spot")
    }

    func testInformationNamesTheAuthorVersionAndDayAndOneSignerLine() {
        let signed = SpotInformation(author: "@tony", version: "3", updated: "8 Dec", signer: "@tony")
        XCTAssertEqual(signed.facts.map(\.name), ["Author", "Version", "Updated"])
        XCTAssertEqual(signed.facts.map(\.value), ["@tony", "3", "8 Dec"])
        XCTAssertEqual(signed.signedLine, "Signed by @tony")
        XCTAssertEqual(SpotInformation(isEdited: true).signedLine, "Edited by you, so updates wait")
        XCTAssertEqual(SpotInformation().facts.map(\.value), ["No one"])
    }

    func testAStoreSpotShowsItsPageToGetItWithNoLocation() async throws {
        try await arrange()

        model.show(tab: .store)
        model.pick("clock")

        XCTAssertEqual(manage.pickedItem?.facts.map(\.name), ["Author"])
        XCTAssertNil(fact("On the Panel"))
        try await wait("the page of clock", until: { model.arrangeStore?.page?.id == "clock" })
    }

    func testAStoreSpotYouDontHaveOffersGetAndYourSpotOffersUpdateOnlyWhenOneWaits() async throws {
        try await arrange()
        model.show(tab: .store)
        model.pick("clock")
        XCTAssertEqual(manage.pickedItem?.offer, .get)

        model.show(tab: .library)
        model.pick("beta")
        var item = try XCTUnwrap(manage.pickedItem)
        XCTAssertEqual(item.offer, .panel(.remove))
        XCTAssertEqual(item.offer?.title, "Remove from Panel")
        item.hasUpdate = true
        XCTAssertEqual(item.offer, .update)
        item.fix = "Allow…"
        XCTAssertEqual(item.offer, .allow("Allow…"))
        model.switchPickedPanel()
        XCTAssertEqual(manage.pickedItem?.offer, .panel(.add))
        model.pick("openspot:general")
        XCTAssertNil(manage.pickedItem?.offer)
    }

    func testTheToolbarNamesAPickedSpotOnlyOnceItsHeroIsOutOfSight() async throws {
        try await arrange()

        model.pick("beta")
        XCTAssertFalse(manage.showsTitle)
        manage.see(hero: false)
        XCTAssertTrue(manage.showsTitle)
        model.show(tab: .store)
        model.pick("clock")
        XCTAssertFalse(manage.showsTitle)
        model.show(tab: .library)
        model.pick("openspot:general")
        XCTAssertTrue(manage.showsTitle)
    }

    func testTheBylineOfAHeroNamesItsAuthor() async throws {
        var item = ManageItem(id: "clock", kind: .store(Spot(id: "clock", name: "Clock", url: folder)), title: "Clock", line: "")
        XCTAssertEqual(item.byline(from: nil), "")
        item.author = "Tony"
        XCTAssertEqual(item.byline(from: nil), "Tony")
        item.version = "3"
        XCTAssertEqual(item.byline(from: nil), "Tony · 3")
    }

    func testTheHeroStagesTheCardItsPanelNoteOrTheSearchFieldOfASpotThatCannotGoOnThePanel() {
        var answers = Spot(id: "sum", name: "Sum", url: folder)
        var item = ManageItem(id: "sum", kind: .spot(answers), title: "Sum", line: "")
        XCTAssertEqual(item.stage, .searchField(.search))
        answers.uses = [.attachment]
        XCTAssertEqual(ManageItem(id: "sum", kind: .spot(answers), title: "Sum", line: "").stage, .searchField(.attachment))
        item.isOffPanel = true
        XCTAssertEqual(item.stage, .card)
        item.isOffPanel = false
        item.isOnPanel = true
        XCTAssertEqual(item.stage, .onPanel)
        XCTAssertEqual(ManageItem(id: "clock", kind: .store(answers), title: "Clock", line: "").stage, .card)
    }

    func testARowShowsAtMostOneMarkWithNeedsYouBeforeAnUpdateBeforeARun() async throws {
        try await arrange()
        model.show(tab: .store)
        model.pick("clock")
        XCTAssertEqual(manage.pickedItem?.mark, .get)

        model.show(tab: .library)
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
        model.show(tab: .store)
        model.pick("clock")
        XCTAssertTrue(manage.isAboutOpen)
        model.show(tab: .library)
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
}
