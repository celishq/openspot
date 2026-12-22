import XCTest
@testable import OpenspotCore

@MainActor
final class LookSpotPickTests: PanelCase {
    private func arrange() async throws {
        try script("a", toml: "title = 'A'", "")
        try script("b", toml: "title = 'B'", "")
        await model.reload()
        model.openHub(at: .settings)
    }

    func testAClickOnACardWhileAppearanceShowsPicksThatSpotAndAClickAgainLetsItGo() async throws {
        try await arrange()
        model.pick("openspot:\(SettingsPage.Section.look.rawValue)")

        model.tap("a")
        XCTAssertEqual(model.lookCard, "a")
        model.tap("b")
        XCTAssertEqual(model.lookCard, "b")
        model.tap("b")
        XCTAssertNil(model.lookCard)
    }

    func testLeavingAppearanceLetsThePickedSpotGo() async throws {
        try await arrange()
        model.pick("openspot:\(SettingsPage.Section.look.rawValue)")
        model.tap("a")

        model.pick("openspot:\(SettingsPage.Section.general.rawValue)")

        XCTAssertNil(model.lookCard)
    }

    func testEndingThePickOfASpotReturnsToTheLookOnTheSamePage() async throws {
        try await arrange()
        model.pick("openspot:\(SettingsPage.Section.look.rawValue)")
        model.tap("a")

        model.endLookPick()

        XCTAssertNil(model.lookCard)
        XCTAssertNil(model.lookFrame)
        XCTAssertEqual(model.shownPage, .look)
    }

    func testTheBackStepFromTheLookOfASpotReturnsToTheLookOfTheTheme() async throws {
        try await arrange()
        model.pick("openspot:\(SettingsPage.Section.look.rawValue)")
        model.tap("a")
        XCTAssertTrue(model.canGoBack)

        model.goBack()

        XCTAssertNil(model.lookCard)
        XCTAssertEqual(model.shownPage, .look)
    }

    func testLeavingAppearanceKeepsOnlyThePicturesOfTheWornLook() async throws {
        try await arrange()
        model.pick("openspot:\(SettingsPage.Section.look.rawValue)")
        XCTAssertEqual(host.keptWornPictures, 0)

        model.pick("openspot:\(SettingsPage.Section.general.rawValue)")

        XCTAssertEqual(host.keptWornPictures, 1)
    }

    func testAClickOnACardOnAnotherPagePicksNoSpot() async throws {
        try await arrange()
        model.pick("openspot:\(SettingsPage.Section.general.rawValue)")

        model.tap("a")

        XCTAssertNil(model.lookCard)
    }

    func testTheCardsPlayOnEveryPageOfTheLibraryWhileItsPaneShowsSoTheirLooksMove() async throws {
        try await arrange()
        XCTAssertTrue(model.cardsPlay)

        model.pick("openspot:\(SettingsPage.Section.look.rawValue)")
        XCTAssertTrue(model.cardsPlay)

        model.pick("openspot:\(SettingsPage.Section.general.rawValue)")
        XCTAssertTrue(model.cardsPlay)

        model.showPane(false)
        XCTAssertFalse(model.cardsPlay)
    }

    func testWhileAppearanceShowsACardNeitherMovesNorResizesSoADragOnASticker() async throws {
        try await arrange()
        let before = model.placements
        model.pick("openspot:\(SettingsPage.Section.look.rawValue)")

        model.dragSpot("a", by: CGSize(width: 200, height: 0))
        model.dropSpot(by: CGSize(width: 200, height: 0))
        model.resizeSpot("a", by: CGSize(width: 200, height: 0))
        model.dropResize()

        XCTAssertNil(model.drag)
        XCTAssertNil(model.resize)
        XCTAssertEqual(model.placements, before)
    }

    func testAPickedSpotShowsEachSizeItTakesAndItsSheetAndStylesTheSizeItHasOnThePanel() async throws {
        try await arrange()
        model.pick("openspot:\(SettingsPage.Section.look.rawValue)")

        model.tap("a")

        XCTAssertEqual(model.lookFrames, SpotSize.all.map(LookFrame.card) + [.sheet, .menu])
        XCTAssertEqual(model.lookSize, model.visible.first { $0.id == "a" }?.size)
    }

    func testAClickOnAnotherSizeStylesThatSizeAndLettingTheSpotGoDropsIt() async throws {
        try await arrange()
        model.pick("openspot:\(SettingsPage.Section.look.rawValue)")
        model.tap("a")

        model.pickLookFrame(.card(.strip))
        XCTAssertEqual(model.lookFrame, .card(.strip))

        model.tap("a")
        XCTAssertNil(model.lookFrame)
        model.pickLookFrame(.card(.wide))
        XCTAssertNil(model.lookFrame)
    }

    func testAClickOnAStickerOfAnotherFramePicksThatFrameAndTheSticker() async throws {
        try await arrange()
        model.pick("openspot:\(SettingsPage.Section.look.rawValue)")
        model.tap("a")
        model.pickLookFrame(.card(.strip))

        model.pickSticker("fish.gif", on: .menu)

        XCTAssertEqual(model.lookFrame, .menu)
        XCTAssertEqual(model.lookSticker, "fish.gif")
    }

    func testWhileAPictureIsChosenTheFocusStaysOnItsSizeAndItsSpot() async throws {
        try await arrange()
        model.pick("openspot:\(SettingsPage.Section.look.rawValue)")
        model.tap("a")
        model.pickLookFrame(.card(.strip))
        await model.lookStudio.shelf.hold()

        model.pickLookFrame(.card(.wide))
        model.tap("b")
        model.endLookPick()

        XCTAssertEqual(model.lookCard, "a")
        XCTAssertEqual(model.lookFrame, .card(.strip))

        model.lookStudio.shelf.release(keeps: false)
        model.pickLookFrame(.card(.wide))
        XCTAssertEqual(model.lookFrame, .card(.wide))
    }

    func testASpotThatOpensASheetOffersItsSheetToStyle() async throws {
        try script("l", toml: "title = 'L'", "printf 'item=a\\ntitle=A\\n'")
        try await arrange()
        model.pick("openspot:\(SettingsPage.Section.look.rawValue)")
        model.tap("l")

        model.pickLookFrame(.sheet)

        XCTAssertTrue(model.lookFrames.contains(.sheet))
        XCTAssertEqual(model.lookFrame, .sheet)
        XCTAssertNil(model.lookSize)
        try await wait("the sheet's own rows") { model.runsByID["l"]?.list.shown.map(\.title) == ["A"] }

        model.tap("l")
        XCTAssertEqual(model.runsByID["l"]?.isOpen, false)
    }
}
