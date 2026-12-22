import XCTest
@testable import OpenspotCore

@MainActor
final class LookStudioTests: PanelCase {
    private var studio: LookStudio {
        model.lookStudio
    }

    private var worn: ThemeSurfaces {
        ThemeFolder(config: model.files.config).readSurfaces()
    }

    override func setUpFolder() throws {
        let theme = configFolder.appendingPathComponent("themes/Mine.theme")
        try FileManager.default.createDirectory(at: theme, withIntermediateDirectories: true)
        try "".write(to: theme.appendingPathComponent("theme.toml"), atomically: true, encoding: .utf8)
        _ = try places().config.change { $0.set(theme: "Mine") }
    }

    private func arrange() async throws {
        try script("a", toml: "title = 'A'", "")
        try script("b", toml: "title = 'B'", "")
        await model.reload()
        model.openHub(at: .settings)
    }

    func testAStickerDroppedOnThePanelLiesWhereItWasDropped() async throws {
        try await arrange()
        XCTAssertTrue(model.openSettings(at: .look))

        await studio.drop(try sea(), as: .stickers, at: CGPoint(x: 125, y: 250), in: [nil: CGRect(x: 100, y: 200, width: 100, height: 100)])

        let sticker = try XCTUnwrap(worn.panel?.stickers.last)
        XCTAssertEqual([sticker.x, sticker.y], [0.25, 0.5])
        XCTAssertEqual(sticker.part, .panel)
        XCTAssertEqual(model.lookSticker, sticker.id)
    }

    func testAStickerDroppedWithOneSizePickedLiesOnThatSizeAlone() async throws {
        try await arrange()
        _ = await studio.edit(spot: "a")
        let frame = try XCTUnwrap(model.lookFrame)
        await studio.apply(alone: true)

        await studio.drop(try sea(), as: .stickers, at: CGPoint(x: 10, y: 80), in: [frame: CGRect(x: 0, y: 0, width: 100, height: 100)])

        let sticker = try XCTUnwrap(worn.levels["a@\(frame.name)"]?.stickers?.last)
        XCTAssertEqual([sticker.on(frame).x, sticker.on(frame).y], [0.1, 0.8])
        XCTAssertFalse(sticker.on(frame).hidden)
        XCTAssertTrue(LookFrame.fitted.filter { $0 != frame }.allSatisfy { sticker.on($0).hidden })
        XCTAssertNil(worn.levels["a"])
        XCTAssertEqual(worn.panel?.stickers ?? [], [])
    }

    func testAStickerDroppedWithAllSizesPickedLiesOnEverySize() async throws {
        try await arrange()
        _ = await studio.edit(spot: "a")
        await studio.apply(alone: false)

        await studio.drop(try sea(), as: .stickers, at: .zero, in: [:])

        let sticker = try XCTUnwrap(worn.levels["a"]?.stickers?.last)
        XCTAssertTrue(LookFrame.fitted.allSatisfy { !sticker.on($0).hidden })
    }

    func testAPictureDroppedOnAPickedSpotDressesThatSpotAlone() async throws {
        try await arrange()
        _ = await studio.edit(spot: "a")
        await studio.apply(alone: false)

        await studio.drop(try sea(), as: .pictures, at: .zero, in: [:])

        XCTAssertEqual(worn.skin(of: .card("a")).picture?.lastPathComponent, "Sea.png")
        XCTAssertNil(worn.panel?.picture)
        XCTAssertNotEqual(worn.skin(of: .card("b")).picture?.lastPathComponent, "Sea.png")
    }

    func testAPictureDroppedWithOneSizePickedDressesThatSizeAlone() async throws {
        try await arrange()
        _ = await studio.edit(spot: "a")
        let frame = try XCTUnwrap(model.lookFrame)
        await studio.apply(alone: true)

        await studio.drop(try sea(), as: .pictures, at: .zero, in: [:])

        XCTAssertEqual(worn.skin(of: .card("a", on: frame)).picture?.lastPathComponent, "Sea.png")
        XCTAssertNil(worn.levels["a"])
        XCTAssertNil(worn.panel?.picture)
    }

    func testASwitchOfSetupWearsTheSkinOfItsTheme() async throws {
        try await arrange()
        var skin = Skin(in: try temporaryFolder())
        skin.material = .soft
        let look = Look(theme: Theme(), skin: skin, cards: [:])

        await ModelApp(model: model).take(SetupChange(name: "Work", left: "Personal", stopped: [], changed: []), look: look)

        XCTAssertEqual(host.skins.last??.material, .soft)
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

    func testTheSettingsBookWritesWhatThePanelWears() async throws {
        try await arrange()
        await studio.wear(picture: try sea())

        await model.settingsBook.flushLook?()

        XCTAssertEqual(worn.panel?.picture?.lastPathComponent, "Sea.png")
        XCTAssertEqual(studio.shelf.target, .panel)
    }

    func testOpenEditsTheThemeInUseAlsoWhenAnotherWasEdited() async throws {
        try await arrange()
        takeCalls(mac: Mac(theme: Repo.theme))
        _ = await studio.open(picture: nil)
        XCTAssertEqual(model.settingsBook.lookEdit?.name, "Mine")
        _ = try ThemeFolder(config: model.files.config, builtIn: Repo.theme).duplicate("Mine")

        _ = await studio.open(picture: nil)

        XCTAssertEqual(model.settingsBook.lookEdit?.name, "Mine copy")
    }

    func testAPictureOpenedWhileASpotIsEditedDressesThePanelOfACopy() async throws {
        try await arrange()
        takeCalls(mac: Mac(theme: Repo.theme))
        _ = await studio.edit(spot: "a")
        await studio.aim(at: .card("a"))
        await studio.shelf.newLevel()

        let isOpen = await studio.open(picture: try sea())
        await studio.shelf.save()

        XCTAssertTrue(isOpen)
        XCTAssertNil(model.lookCard)
        XCTAssertEqual(model.files.config.read().theme, "Mine copy")
        XCTAssertEqual(worn.panel?.picture?.lastPathComponent, "Sea.png")
        XCTAssertNil(worn.levels["a"]?.picture)
    }

    func testAnEditOfABuiltInThemeGoesToACopyOfIt() async throws {
        try await arrange()
        takeCalls(mac: Mac(theme: Repo.theme))
        _ = try model.files.config.change { $0.set(theme: "Openspot") }

        await studio.material(of: .card("a"), to: .liquid)
        await studio.shelf.save()

        XCTAssertEqual(model.files.config.read().theme, "Openspot copy")
        XCTAssertFalse(worn.isBuiltIn)
        XCTAssertEqual(worn.skin(of: .card("a")).material, .liquid)
    }

    func testTheColoursOfACardMakeItsOwnLookAndTheCardTintsOnlyItsBackground() async throws {
        try await arrange()
        let red = try XCTUnwrap(ThemeColor(text: "#FF0000"))

        await studio.colours(of: .card("a"), isDark: true, to: [.background: "#FF0000", .text: "#FF0000"])
        await studio.shelf.save()

        let look = try XCTUnwrap(studio.shelf.skin)
        XCTAssertEqual(studio.shelf.target, .card("a"))
        XCTAssertFalse(studio.shelf.follows)
        XCTAssertEqual(look.colours.colour(.background, isDark: true), red.with(alpha: SpotTokens.lookCardTint))
        XCTAssertEqual(look.colours.colour(.text, isDark: true), red)
        XCTAssertEqual(worn.skin(of: .card("a")), look)
    }

    func testAllSpotsGivesACardThePanelsLookAgain() async throws {
        try await arrange()
        await studio.colours(of: .card("a"), isDark: false, to: [.selection: "#00FF00"])

        await studio.useAll(.card("a"))
        await studio.shelf.save()

        XCTAssertTrue(studio.shelf.follows)
        XCTAssertFalse(worn.own.contains("a"))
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
        let wide = LookTarget.card("a", on: .card(.wide))

        await studio.material(of: wide, to: .liquid)
        await studio.shelf.save()

        let look = try XCTUnwrap(studio.shelf.skin)
        XCTAssertEqual(studio.shelf.target, wide)
        XCTAssertFalse(studio.shelf.follows)
        XCTAssertEqual(look.material, .liquid)
        XCTAssertEqual(worn.skin(of: wide), look)
        XCTAssertEqual(worn.own, ["a@wide"])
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

    func testAPickedSpotIsStyledAtItsSizeAloneEachTimeUnlessItHasOneSize() async throws {
        try await arrange()

        studio.pick("a", on: .card(.square), hasSizes: true)
        XCTAssertEqual(studio.target, .card("a", on: .card(.square)))
        XCTAssertEqual(worn.own, [])

        await studio.apply(alone: false)
        studio.focus("a", on: .card(.wide))
        XCTAssertEqual(studio.target, .card("a"))

        studio.pick("a", on: .card(.square), hasSizes: true)
        XCTAssertTrue(studio.isAlone)

        studio.pick("b", on: .card(.square), hasSizes: false)
        XCTAssertEqual(studio.target, .card("b"))
    }

    func testApplyingToOneSizeWritesNothingUntilTheFirstChangeWhichStylesThatSizeAlone() async throws {
        try await arrange()
        await studio.colours(of: .card("a"), isDark: false, to: [.background: "#112233"])
        await studio.shelf.save()
        let shared = worn.skin(of: .card("a"))
        studio.focus("a", on: .card(.square))

        await studio.apply(alone: true)
        XCTAssertEqual(studio.target, .card("a", on: .card(.square)))
        XCTAssertFalse(worn.own.contains("a@square"))

        await studio.colours(of: try XCTUnwrap(studio.target), isDark: false, to: [.background: "#445566"])
        await studio.shelf.save()

        XCTAssertTrue(worn.own.contains("a@square"))
        XCTAssertEqual(worn.skin(of: .card("a")), shared)
        XCTAssertFalse(worn.own.contains("a@wide"))
    }

    func testAResetOfOneSizeDropsOnlyItsLookAndAResetOfAllSizesGivesTheSpotBackToTheTheme() async throws {
        try await arrange()
        await studio.colours(of: .card("a"), isDark: false, to: [.background: "#112233"])
        await studio.shelf.save()
        let shared = worn.skin(of: .card("a"))
        try await ownSize(.card(.wide), of: "a")
        try await ownSize(.card(.square), of: "a")

        XCTAssertTrue(studio.canReset)
        await studio.reset()
        XCTAssertFalse(worn.own.contains("a@square"))
        XCTAssertTrue(worn.own.contains("a@wide"))
        XCTAssertEqual(worn.skin(of: .card("a")), shared)

        await studio.apply(alone: false)
        XCTAssertTrue(studio.canReset)
        await studio.reset()

        XCTAssertEqual(worn.own, [])
        XCTAssertFalse(studio.canReset)
    }

    func testATryOnASizeThatFollowsGivesItALookOfItsOwnAndCancelTakesItAway() async throws {
        try await arrange()
        await studio.colours(of: .card("a"), isDark: false, to: [.background: "#112233"])
        await studio.shelf.save()
        let before = worn
        studio.focus("a", on: .card(.square))
        await studio.apply(alone: true)

        await studio.startTry(of: "a")
        _ = await studio.shelf.wear(picture: try sea())

        XCTAssertTrue(worn.own.contains("a@square"))
        XCTAssertEqual(studio.shelf.skin?.picture?.lastPathComponent, "Sea.png")
        XCTAssertNil(worn.skin(of: .card("a")).picture)

        await studio.endTry(keeps: false)
        XCTAssertEqual(worn, before)
    }

    func testATryMovesBetweenOneSizeAndAllSizesAndCancelLeavesTheLooksAsTheyWere() async throws {
        try await arrange()
        await studio.colours(of: .card("a"), isDark: false, to: [.background: "#112233"])
        await studio.shelf.save()
        let before = worn
        studio.focus("a", on: .card(.square))

        await studio.startTry(of: "a")
        _ = await studio.shelf.wear(picture: try sea())

        await studio.apply(alone: true)
        XCTAssertEqual(studio.shelf.target, .card("a", on: .card(.square)))
        XCTAssertEqual(studio.shelf.skin?.picture?.lastPathComponent, "Sea.png")

        await studio.apply(alone: false)
        XCTAssertEqual(studio.shelf.target, .card("a"))
        XCTAssertEqual(studio.shelf.skin?.picture?.lastPathComponent, "Sea.png")
        XCTAssertFalse(worn.own.contains("a@square"))

        await studio.apply(alone: true)
        await studio.endTry(keeps: false)

        XCTAssertFalse(studio.shelf.isHeld)
        XCTAssertEqual(worn, before)
        await studio.aim(at: .card("a"))
        XCTAssertNil(studio.shelf.skin?.picture)
    }

    func testATryOfAllSizesOverASizeWithItsOwnLookDropsItOnlyWhenUsed() async throws {
        try await arrange()
        await studio.colours(of: .card("a"), isDark: false, to: [.background: "#112233"])
        try await ownSize(.card(.wide), of: "a")
        let before = worn
        XCTAssertTrue(before.own.contains("a@wide"))

        studio.focus("a", on: .card(.wide))
        await studio.startTry(of: "a")
        _ = await studio.shelf.wear(picture: try sea())
        await studio.apply(alone: false)
        XCTAssertFalse(worn.own.contains("a@wide"))
        await studio.endTry(keeps: false)
        XCTAssertEqual(worn, before)

        studio.focus("a", on: .card(.wide))
        await studio.apply(alone: true)
        await studio.startTry(of: "a")
        _ = await studio.shelf.wear(picture: try sea())
        await studio.apply(alone: false)
        await studio.endTry(keeps: true)
        await studio.shelf.save()

        XCTAssertFalse(worn.own.contains("a@wide"))
        XCTAssertEqual(worn.own, ["a"])
        XCTAssertEqual(studio.shelf.skin?.picture?.lastPathComponent, "Sea.png")
    }
}
