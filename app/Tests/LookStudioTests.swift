import XCTest
@testable import OpenspotCore

@MainActor
final class LookStudioTests: PanelCase {
    private var studio: LookStudio {
        model.lookStudio
    }

    private var worn: Skin? {
        Skin.worn(in: model.files.config.read())
    }

    private func arrange() async throws {
        try script("a", toml: "title = 'A'", "")
        try script("b", toml: "title = 'B'", "")
        await model.reload()
        model.arrange(at: .settings)
    }

    func testAnEditOfASpotOffThePanelOpensNothing() async throws {
        try await arrange()

        let isOpen = await studio.edit(spot: "gone")

        XCTAssertFalse(isOpen)
        XCTAssertNil(model.lookCard)
    }

    func testAnEditOfASpotPicksItsCardAndOpensAppearance() async throws {
        try await arrange()

        let isOpen = await studio.edit(spot: "a")

        XCTAssertTrue(isOpen)
        XCTAssertEqual(model.lookCard, "a")
        XCTAssertTrue(model.isLookShown)
    }

    func testThePanelIsMadeOnceAndWornAndTheSettingsBookFlushesItsEdits() async throws {
        try await arrange()

        let shelf = await studio.ensurePanel()
        let made = try XCTUnwrap(shelf.panel)
        await studio.ensurePanel()
        await model.settingsBook.flushLook?()

        XCTAssertEqual(studio.shelf.panel?.folder, made.folder)
        XCTAssertEqual(worn?.folder.standardizedFileURL, made.folder.standardizedFileURL)
        XCTAssertEqual(studio.shelf.target, .panel)
    }

    func testTheColoursOfACardMakeItsOwnLookAndTheCardTintsOnlyItsBackground() async throws {
        try await arrange()
        await studio.ensurePanel()
        let red = try XCTUnwrap(ThemeColor(text: "#FF0000"))

        await studio.colours(of: .card("a"), isDark: true, to: [.background: "#FF0000", .text: "#FF0000"])
        await studio.shelf.save()

        let look = try XCTUnwrap(studio.shelf.skin)
        XCTAssertEqual(studio.shelf.target, .card("a"))
        XCTAssertFalse(studio.shelf.follows)
        XCTAssertEqual(look.colours.colour(.background, isDark: true), red.with(alpha: SpotTokens.lookCardTint))
        XCTAssertEqual(look.colours.colour(.text, isDark: true), red)
        XCTAssertEqual(worn?.cardLooks["a"], .worn(look.name))
    }

    func testAllSpotsGivesACardThePanelsLookAgain() async throws {
        try await arrange()
        await studio.ensurePanel()
        await studio.colours(of: .card("a"), isDark: false, to: [.selection: "#00FF00"])

        await studio.useAll(.card("a"))
        await studio.shelf.save()

        XCTAssertTrue(studio.shelf.follows)
        XCTAssertNil(worn?.cardLooks["a"])
    }

    private func sea() throws -> URL {
        let sea = try temporaryFolder().appendingPathComponent("Sea.png")
        try sea.writePicture()
        return sea
    }

    private func ownSize(_ frame: LookFrame, of spot: String) async throws {
        studio.focus(spot, on: frame)
        await studio.apply(alone: true)
        await studio.colours(of: try XCTUnwrap(studio.target), isDark: false, to: [.background: "#445566"])
        await studio.shelf.save()
    }

    func testAMaterialChosenForASizeThatFollowsTheThemeMakesThatSizesOwnLook() async throws {
        try await arrange()
        await studio.ensurePanel()
        let wide = LookTarget.card("a", on: .card(.wide))

        await studio.material(of: wide, to: .liquid)
        await studio.shelf.save()

        let look = try XCTUnwrap(studio.shelf.skin)
        XCTAssertEqual(studio.shelf.target, wide)
        XCTAssertFalse(studio.shelf.follows)
        XCTAssertEqual(look.material, .liquid)
        XCTAssertEqual(worn?.cardLooks[try XCTUnwrap(wide.id)], .worn(look.name))
    }

    func testASpotOpensOnAllSizesAndAFrameWithItsOwnLookOpensAloneWhenPicked() async throws {
        try await arrange()
        await studio.colours(of: .card("a"), isDark: false, to: [.background: "#112233"])
        try await ownSize(.card(.square), of: "a")

        studio.focus("b", on: .card(.square))
        studio.focus("a", on: .card(.square))
        XCTAssertFalse(studio.isAlone)
        XCTAssertEqual(studio.target, .card("a"))

        studio.focus("a", on: .card(.wide))
        XCTAssertFalse(studio.isAlone)
        studio.focus("a", on: .card(.square))
        XCTAssertTrue(studio.isAlone)
        XCTAssertEqual(studio.target, .card("a", on: .card(.square)))
        await studio.apply(alone: false)

        await studio.apply(alone: true)
        studio.focus("a", on: .card(.wide))
        XCTAssertTrue(studio.isAlone)
        XCTAssertEqual(studio.target, .card("a", on: .card(.wide)))

        studio.focus("a", on: .menu)
        XCTAssertTrue(studio.isAlone)
        XCTAssertEqual(studio.target, .card("a", on: .menu))
        studio.focus("b", on: .menu)
        XCTAssertFalse(studio.isAlone)
    }

    func testApplyingToOneSizeWritesNothingUntilTheFirstChangeWhichStylesThatSizeAlone() async throws {
        try await arrange()
        await studio.colours(of: .card("a"), isDark: false, to: [.background: "#112233"])
        let shared = try XCTUnwrap(studio.shelf.skin?.name)
        studio.focus("a", on: .card(.square))

        await studio.apply(alone: true)
        XCTAssertEqual(studio.target, .card("a", on: .card(.square)))
        XCTAssertNil(worn?.cardLooks["a@square"])

        await studio.colours(of: try XCTUnwrap(studio.target), isDark: false, to: [.background: "#445566"])

        XCTAssertNotNil(worn?.cardLooks["a@square"])
        XCTAssertEqual(worn?.cardLooks["a"], .worn(shared))
        XCTAssertNil(worn?.cardLooks["a@wide"])
    }

    func testAResetOfOneSizeDropsOnlyItsLookAndAResetOfAllSizesGivesTheSpotBackToTheTheme() async throws {
        try await arrange()
        await studio.colours(of: .card("a"), isDark: false, to: [.background: "#112233"])
        let shared = try XCTUnwrap(studio.shelf.skin?.name)
        try await ownSize(.card(.wide), of: "a")
        try await ownSize(.card(.square), of: "a")

        XCTAssertTrue(studio.canReset)
        await studio.reset()
        XCTAssertNil(worn?.cardLooks["a@square"])
        XCTAssertNotNil(worn?.cardLooks["a@wide"])
        XCTAssertEqual(worn?.cardLooks["a"], .worn(shared))

        await studio.apply(alone: false)
        XCTAssertTrue(studio.canReset)
        await studio.reset()

        XCTAssertEqual(worn?.cardLooks.keys.filter { LookTarget($0).spot == "a" }, [])
        XCTAssertFalse(studio.canReset)
    }

    func testATryOnASizeThatFollowsGivesItALookOfItsOwnAndCancelTakesItAway() async throws {
        try await arrange()
        await studio.colours(of: .card("a"), isDark: false, to: [.background: "#112233"])
        await studio.shelf.save()
        let before = worn?.cardLooks
        let shared = try XCTUnwrap(studio.shelf.skin?.folder)
        studio.focus("a", on: .card(.square))
        await studio.apply(alone: true)

        await studio.startTry(of: "a")
        _ = await studio.shelf.wear(picture: try sea())

        XCTAssertNotNil(worn?.cardLooks["a@square"])
        XCTAssertEqual(studio.shelf.skin?.picture?.lastPathComponent, "Sea.png")
        XCTAssertNil(try Skin(folder: shared).picture)

        await studio.endTry(keeps: false)
        XCTAssertEqual(worn?.cardLooks, before)
    }

    func testATryMovesBetweenOneSizeAndAllSizesAndCancelLeavesTheLooksAsTheyWere() async throws {
        try await arrange()
        await studio.colours(of: .card("a"), isDark: false, to: [.background: "#112233"])
        await studio.shelf.save()
        let before = worn?.cardLooks
        studio.focus("a", on: .card(.square))

        await studio.startTry(of: "a")
        _ = await studio.shelf.wear(picture: try sea())

        await studio.apply(alone: true)
        XCTAssertEqual(studio.shelf.target, .card("a", on: .card(.square)))
        XCTAssertEqual(studio.shelf.skin?.picture?.lastPathComponent, "Sea.png")

        await studio.apply(alone: false)
        XCTAssertEqual(studio.shelf.target, .card("a"))
        XCTAssertEqual(studio.shelf.skin?.picture?.lastPathComponent, "Sea.png")
        XCTAssertNil(worn?.cardLooks["a@square"])

        await studio.apply(alone: true)
        await studio.endTry(keeps: false)

        XCTAssertFalse(studio.shelf.isHeld)
        XCTAssertEqual(worn?.cardLooks, before)
        await studio.aim(at: .card("a"))
        XCTAssertNil(studio.shelf.skin?.picture)
    }

    func testATryOfAllSizesOverASizeWithItsOwnLookDropsItOnlyWhenUsed() async throws {
        try await arrange()
        await studio.colours(of: .card("a"), isDark: false, to: [.background: "#112233"])
        try await ownSize(.card(.wide), of: "a")
        let before = try XCTUnwrap(worn?.cardLooks)
        XCTAssertNotNil(before["a@wide"])

        studio.focus("a", on: .card(.wide))
        await studio.startTry(of: "a")
        _ = await studio.shelf.wear(picture: try sea())
        await studio.apply(alone: false)
        XCTAssertNil(worn?.cardLooks["a@wide"])
        await studio.endTry(keeps: false)
        XCTAssertEqual(worn?.cardLooks, before)

        studio.focus("a", on: .card(.wide))
        await studio.apply(alone: true)
        await studio.startTry(of: "a")
        _ = await studio.shelf.wear(picture: try sea())
        await studio.apply(alone: false)
        await studio.endTry(keeps: true)
        await studio.shelf.save()

        XCTAssertNil(worn?.cardLooks["a@wide"])
        XCTAssertEqual(worn?.cardLooks["a"], before["a"])
        XCTAssertEqual(studio.shelf.skin?.picture?.lastPathComponent, "Sea.png")
    }
}
