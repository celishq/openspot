import XCTest
@testable import OpenspotCore

@MainActor
final class SkinShelfTests: XCTestCase {
    private var root = URL(fileURLWithPath: "/")
    private var worn: [Skin?] = []

    override func setUp() async throws {
        root = try temporaryFolder()
        worn = []
    }

    private var config: ConfigFile { ConfigFile(url: root.appendingPathComponent("config.toml")) }

    private var looks: URL { root.appendingPathComponent("looks") }

    private var panel: Skin? { Skin.worn(in: config.read()) }

    private func shelf(pause: Duration = .seconds(600)) -> SkinShelf {
        SkinShelf(folder: root.appendingPathComponent("skins"), looks: looks, config: config, pause: pause, labels: { _ in ["wool": 0.9] }, wear: { self.worn.append($0) })
    }

    private func picture(_ name: String = "Blue fur.png") throws -> URL {
        let url = root.appendingPathComponent(name)
        try url.writePicture()
        return url
    }

    func testAPictureBecomesASkinThatOpenspotWears() async throws {
        let shelf = shelf(), photo = try picture()

        let isTaken = await shelf.take(photo)

        let skin = try XCTUnwrap(shelf.skin)
        XCTAssertTrue(isTaken)
        XCTAssertEqual(skin.material, .soft)
        XCTAssertEqual(skin.name, "Blue fur")
        XCTAssertNotEqual(skin.picture, photo)
        XCTAssertEqual(worn, [skin])
        XCTAssertEqual(config.read().skin, skin.folder.path)
        XCTAssertEqual(try Skin(folder: skin.folder), skin)
    }

    func testAChangeOfThePanelSkinIsWornAtOnceBeforeItIsSaved() async throws {
        let shelf = shelf()
        _ = await shelf.take(try picture())
        var next = try XCTUnwrap(shelf.skin)
        next.material = .liquid

        shelf.change(next)

        XCTAssertEqual(worn.last??.material, .liquid)
    }

    func testAShelfIsChangedOnlyWhileItsSkinDiffersFromTheOneItWasMarkedUnchangedWith() async throws {
        let shelf = shelf()
        _ = await shelf.take(try picture())
        shelf.markUnchanged()
        XCTAssertFalse(shelf.isChanged)
        var next = try XCTUnwrap(shelf.skin)
        let before = next.material

        next.material = before == .liquid ? .hard : .liquid
        shelf.change(next)
        XCTAssertTrue(shelf.isChanged)
        next.material = before
        shelf.change(next)
        XCTAssertFalse(shelf.isChanged)
        next.material = before == .flat ? .hard : .flat
        shelf.change(next)
        shelf.markUnchanged()
        XCTAssertFalse(shelf.isChanged)
    }

    func testAChangeOfASpotLookIsShownAtOnceBeforeItIsSaved() async throws {
        let shelf = shelf()
        var shown: [String] = []
        shelf.show = { id, _ in shown.append(id) }
        _ = await shelf.take(try picture())
        await shelf.aim(at: .card("weather"))
        _ = await shelf.wear(picture: try picture("Water.png"))
        var next = try XCTUnwrap(shelf.skin)
        next.material = .hard

        shelf.change(next)

        XCTAssertEqual(shown.last, "weather")
    }

    func testASpotWearsALookThenPlainThenTheLookOfAllSpots() async throws {
        var spots: [[String: Skin?]] = []
        let shelf = SkinShelf(folder: root.appendingPathComponent("skins"), looks: looks, config: config, pause: .seconds(600), labels: { _ in [:] }, wear: { self.worn.append($0) }, wearSpots: { spots.append($0) })
        _ = await shelf.take(try picture("All.png"))
        let all = try XCTUnwrap(shelf.skin)

        await shelf.aim(at: .card("weather"))
        XCTAssertTrue(shelf.follows)
        XCTAssertNil(shelf.skin)

        _ = await shelf.wear(picture: try picture("Water.png"))
        await shelf.save()
        let water = try XCTUnwrap(shelf.skin)
        XCTAssertTrue(water.isLook)
        XCTAssertEqual(water.folder.deletingLastPathComponent().lastPathComponent, "looks")
        XCTAssertEqual(panel?.cardLooks, ["weather": .worn(water.name)])
        XCTAssertEqual(config.read().skin, all.folder.path)
        XCTAssertEqual(spots.last?["weather"]??.folder, water.folder)
        XCTAssertFalse(shelf.follows)

        await shelf.wear(look: nil)
        XCTAssertEqual(panel?.cardLooks, ["weather": .plain])
        XCTAssertNil(shelf.skin)
        XCTAssertFalse(shelf.follows)

        await shelf.follow()
        XCTAssertEqual(panel?.cardLooks, [:])
        XCTAssertTrue(shelf.follows)
        XCTAssertEqual(spots.last, [:])

        await shelf.aim(at: .panel)
        XCTAssertEqual(shelf.skin?.folder, all.folder)
    }

    func testUseForAllSpotsGivesEverySpotTheLookOfOne() async throws {
        let shelf = shelf()
        await shelf.aim(at: .card("calendar"))
        _ = await shelf.addSticker(try picture("horn.png"), part: .cards)
        let horn = try XCTUnwrap(shelf.skin)

        await shelf.applyToAll()

        XCTAssertEqual(panel?.cardLook, horn.name)
        XCTAssertEqual(panel?.cardLooks, [:])
        XCTAssertTrue(shelf.follows)
        await shelf.aim(at: .card("weather"))
        XCTAssertTrue(shelf.follows)
        XCTAssertEqual(shelf.skin?.folder, horn.folder)
    }

    func testALookIsSharedSoAChangeOnOneSpotShowsOnEachSpotThatWearsIt() async throws {
        let shelf = shelf()
        await shelf.aim(at: .card("calendar"))
        _ = await shelf.addSticker(try picture("horn.png"), part: .cards)
        await shelf.applyToAll()

        await shelf.aim(at: .card("weather"))
        var next = try XCTUnwrap(shelf.skin)
        next.stickers[0].x = 0.1
        shelf.change(next)
        await shelf.aim(at: .card("calendar"))

        XCTAssertEqual(shelf.skin?.stickers.first?.x, 0.1)
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: looks.path).filter { $0.hasSuffix(".look") }, ["Look 1.look"])
    }

    func testANewLookIsNumberedAndWornByTheSpot() async throws {
        let shelf = shelf()
        await shelf.aim(at: .card("weather"))

        await shelf.newLook()
        await shelf.newLook()

        XCTAssertEqual(shelf.list.cardLooks.map(Skin.name(of:)), ["Look 1", "Look 2"])
        XCTAssertEqual(panel?.cardLooks, ["weather": .worn("Look 2")])
        XCTAssertEqual(shelf.skin?.name, "Look 2")
        XCTAssertEqual(try Skin(folder: XCTUnwrap(shelf.skin).folder).lay, .cards)
    }

    func testASpotThatFollowsTheLookOfAllSpotsStartsItsOwnLookFromWhatItWears() async throws {
        let shelf = shelf()
        _ = await shelf.take(try picture())
        var panel = try XCTUnwrap(shelf.skin)
        panel.material = .liquid
        panel[.waviness] = 7
        shelf.change(panel)
        await shelf.save()
        await shelf.aim(at: .card("weather"))

        await shelf.newLook()

        let look = try XCTUnwrap(shelf.skin)
        let saved = try Skin(folder: look.folder)
        XCTAssertEqual(saved.material, .liquid)
        XCTAssertEqual(saved[.waviness], 7)
        XCTAssertEqual(saved.lay, .cards)
        XCTAssertEqual(saved.picture?.deletingLastPathComponent().standardizedFileURL, look.folder.standardizedFileURL)
        XCTAssertTrue(FileManager.default.fileExists(atPath: try XCTUnwrap(saved.picture).path))
    }

    func testAllSpotsWearsTheLookThatIsPickedForThem() async throws {
        let shelf = shelf()
        await shelf.aim(at: .card("weather"))
        await shelf.newLook()
        let look = try XCTUnwrap(shelf.list.cardLooks.first)

        await shelf.aim(at: .everyCard)
        await shelf.wear(look: look)

        XCTAssertEqual(panel?.cardLook, "Look 1")
        XCTAssertEqual(shelf.skin?.name, "Look 1")
        XCTAssertFalse(shelf.follows)
        await shelf.wear(look: nil)
        XCTAssertNil(panel?.cardLook)
    }

    func testAStickerAddedOnASpotTakesItsPlaceOnThatSizeAlone() async throws {
        let shelf = shelf()
        await shelf.aim(at: .card("weather"))

        _ = await shelf.addSticker(try picture("horn.png"), part: .cards, x: 0.2, y: 0.3, on: .card(.small))

        let horn = try XCTUnwrap(shelf.skin?.stickers.first)
        XCTAssertEqual(horn.fits[SpotSize.small.name], SkinSticker.Fit(x: 0.2, y: 0.3, size: 64))
        XCTAssertEqual(horn.fits[SpotSize.wide.name]?.hidden, true)
    }

    func testAStickerAddedOnOneSizeShowsOnThatSizeAloneAndNotOnTheWindow() async throws {
        for focused in SpotSize.all {
            let shelf = shelf()
            await shelf.aim(at: .card("weather"))

            _ = await shelf.addSticker(try picture("horn \(focused.name).png"), part: .cards, x: 0.2, y: 0.3, on: .card(focused))

            let horn = try XCTUnwrap(shelf.skin?.stickers.last)
            for size in SpotSize.all {
                XCTAssertEqual(horn.on(size).hidden, size != focused, "added on \(focused.name), seen on \(size.name)")
            }
            XCTAssertTrue(horn.on(LookFrame.sheet).hidden, "added on \(focused.name), seen on the window")
        }
    }

    func testEachStickerOfAllSizesIsListedOncePerFrameAndOneOfOneSizeOnlyThere() async throws {
        let shelf = shelf()
        await shelf.aim(at: .card("weather"))
        _ = await shelf.addSticker(try picture("snowman.png"), part: .cards, x: 0.2, y: 0.3)
        _ = await shelf.addSticker(try picture("horn.png"), part: .cards, x: 0.4, y: 0.6, on: .card(.wide))
        let skin = try XCTUnwrap(shelf.skin)
        let frames: [LookFrame] = [.card(.small), .card(.wide), .sheet]

        let all = skin.framed(on: frames)
        let wide = skin.framed(on: [.card(.wide)])

        XCTAssertEqual(all.map(\.id), ["snowman.png@small", "snowman.png@wide", "snowman.png@sheet", "horn.png@wide"])
        XCTAssertEqual(wide.map(\.id), ["snowman.png@wide", "horn.png@wide"])
        XCTAssertEqual(skin.framed(on: [.card(.small)]).map(\.id), ["snowman.png@small"])
        XCTAssertEqual(wide.last?.sticker.x, 0.4)
    }

    func testRemovingAStickerFromOneFrameHidesItThereAndRemovingItFromItsLastFrameDropsIt() async throws {
        let shelf = shelf()
        await shelf.aim(at: .card("weather"))
        _ = await shelf.addSticker(try picture("snowman.png"), part: .cards, x: 0.2, y: 0.3)
        var skin = try XCTUnwrap(shelf.skin)
        let frames: [LookFrame] = [.card(.small), .card(.wide)]

        skin.remove(sticker: "snowman.png", on: .card(.wide), of: frames)
        XCTAssertEqual(skin.framed(on: frames).map(\.id), ["snowman.png@small"])

        skin.remove(sticker: "snowman.png", on: .card(.small), of: frames)
        XCTAssertEqual(skin.stickers, [])
    }

    func testAStickerOfTheWindowAndOneOfTheMenuAreTwoStickersThatEachKeepTheirOwnPlace() async throws {
        let shelf = shelf()
        await shelf.aim(at: .card("weather"))
        _ = await shelf.addSticker(try picture("snowman.png"), part: .cards, x: 0.2, y: 0.3, on: .sheet)
        _ = await shelf.addSticker(try picture("horn.png"), part: .cards, x: 0.7, y: 0.8, on: .menu)
        await shelf.save()
        let read = try Skin(folder: try XCTUnwrap(shelf.skin?.folder))

        XCTAssertEqual(read.framed(on: [.sheet]).map(\.id), ["snowman.png@sheet"])
        XCTAssertEqual(read.framed(on: [.menu]).map(\.id), ["horn.png@menu"])
        XCTAssertEqual(read.framed(on: [.menu]).first?.sticker.x, 0.7)
    }

    func testAStickerAddedOnTheWindowShowsThereAloneAndKeepsItsPlaceThroughASave() async throws {
        let shelf = shelf()
        await shelf.aim(at: .card("weather"))

        _ = await shelf.addSticker(try picture("horn.png"), part: .cards, x: 0.2, y: 0.3, on: .sheet)
        await shelf.save()
        let folder = try XCTUnwrap(shelf.skin?.folder)
        let horn = try XCTUnwrap(try Skin(folder: folder).stickers.first)

        XCTAssertFalse(horn.on(LookFrame.sheet).hidden)
        XCTAssertEqual(horn.on(LookFrame.sheet).x, 0.2)
        XCTAssertTrue(SpotSize.all.allSatisfy { horn.on($0).hidden })
    }

    func testAStickerOfAllSizesShowsOnOneSizeAndItsFirstMoveThereMakesThatSizeALookOfItsOwn() async throws {
        let shelf = shelf()
        await shelf.aim(at: .card("weather"))
        await shelf.newLook()
        _ = await shelf.addSticker(try picture("snowman.png"), part: .cards, x: 0.2, y: 0.3)
        await shelf.save()
        let shared = try XCTUnwrap(shelf.skin?.folder)
        let wide = LookTarget.card("weather", on: .card(.wide))

        await shelf.aim(at: wide)
        XCTAssertTrue(shelf.follows)
        var next = try XCTUnwrap(shelf.skin)
        let snowman = try XCTUnwrap(next.stickers.first)
        var moved = snowman
        moved.x = 0.8
        next.stickers[0] = snowman.fitting(moved, on: .card(.wide))
        shelf.change(next)
        await shelf.save()

        XCTAssertFalse(shelf.follows)
        XCTAssertEqual(shelf.target, wide)
        let own = try XCTUnwrap(shelf.skin)
        XCTAssertNotEqual(own.folder, shared)
        XCTAssertNotNil(panel?.cardLooks[wide.id ?? ""])
        let kept = try XCTUnwrap(try Skin(folder: own.folder).stickers.first)
        XCTAssertEqual(kept.on(.wide).x, 0.8)
        XCTAssertTrue(FileManager.default.fileExists(atPath: kept.picture.path))
        XCTAssertEqual(kept.picture.deletingLastPathComponent().standardizedFileURL, own.folder.standardizedFileURL)
        XCTAssertEqual(try Skin(folder: shared).stickers.first?.on(.wide).x, 0.2)
    }

    func testAPictureTriedWhileTheFocusMovesToAnotherSizeLeavesTheFirstAsItWasAndMovesToTheNext() async throws {
        let shelf = shelf()
        await shelf.aim(at: .card("weather"))
        await shelf.newLook()
        let square = LookTarget.card("weather", on: .card(.square))
        await shelf.aim(at: square)
        await shelf.newLook()
        await shelf.save()
        let first = try XCTUnwrap(shelf.skin?.folder)

        await shelf.hold()
        _ = await shelf.wear(picture: try picture("Sea.png"))
        await shelf.aim(at: .card("weather"))

        XCTAssertTrue(shelf.isHeld)
        XCTAssertEqual(shelf.target, .card("weather"))
        XCTAssertEqual(shelf.skin?.picture?.lastPathComponent, "Sea.png")
        XCTAssertNil(try Skin(folder: first).picture)

        shelf.release(keeps: true)
        await shelf.save()
        let next = try XCTUnwrap(shelf.skin?.folder)
        XCTAssertEqual(try Skin(folder: next).picture?.lastPathComponent, "Sea.png")
        XCTAssertNil(try Skin(folder: first).picture)
    }

    func testOneSizeGivenALookOfItsOwnStartsAsACopyAndTheOtherSizesKeepTheSpotsLook() async throws {
        let shelf = shelf()
        await shelf.aim(at: .card("weather"))
        await shelf.newLook()
        let shared = try XCTUnwrap(shelf.skin?.name)
        let square = LookTarget.card("weather", on: .card(.square))

        await shelf.aim(at: square)
        XCTAssertTrue(shelf.follows)
        XCTAssertEqual(shelf.skin?.name, shared)
        await shelf.newLook()

        let own = try XCTUnwrap(shelf.skin?.name)
        XCTAssertNotEqual(own, shared)
        XCTAssertFalse(shelf.follows)
        XCTAssertEqual(shelf.panel?.cardLooks["weather"], .worn(shared))
        XCTAssertEqual(shelf.panel?.cardLook(of: square.id ?? ""), .worn(own))
        XCTAssertEqual(shelf.panel?.cardLook(of: LookTarget.card("weather", on: .card(.wide)).id ?? ""), .worn(shared))
        XCTAssertEqual(shelf.panel?.cardLook(of: LookTarget.card("weather", on: .sheet).id ?? ""), .worn(shared))

        await shelf.follow()
        XCTAssertNil(shelf.panel?.cardLooks[square.id ?? ""])
        XCTAssertEqual(shelf.panel?.cardLooks["weather"], .worn(shared))
    }

    func testANewSkinIsADraftThatOpenspotWearsUntilItIsSaved() async throws {
        let shelf = shelf()

        await shelf.newSkin()

        let skin = try XCTUnwrap(shelf.skin)
        XCTAssertEqual(skin.name, "Skin")
        XCTAssertFalse(skin.saved)
        XCTAssertEqual(shelf.list.drafts.map(Skin.name(of:)), ["Skin"])
        XCTAssertEqual(config.read().skin, skin.folder.path)

        await shelf.keep(true)
        XCTAssertEqual(shelf.list.drafts, [])
        XCTAssertEqual(shelf.list.saved.map(Skin.name(of:)), ["Skin"])
    }

    func testARenamedSkinMovesItsFolderAndStaysWorn() async throws {
        let shelf = shelf()
        _ = await shelf.take(try picture())

        let isRenamed = await shelf.rename(to: "Winter")

        XCTAssertTrue(isRenamed)
        XCTAssertEqual(shelf.skin?.name, "Winter")
        XCTAssertEqual(config.read().skin.map { URL(fileURLWithPath: $0).lastPathComponent }, "Winter.skin")
        XCTAssertEqual(try Skin(folder: XCTUnwrap(shelf.skin).folder).picture?.lastPathComponent, shelf.skin?.picture?.lastPathComponent)
        let isTaken = await shelf.rename(to: "a/b")
        XCTAssertFalse(isTaken)
    }

    func testARenamedLookStaysOnEachSpotThatWearsIt() async throws {
        let shelf = shelf()
        await shelf.aim(at: .card("weather"))
        await shelf.newLook()
        await shelf.applyToAll()
        await shelf.aim(at: .card("calendar"))
        await shelf.newLook()
        let look = try XCTUnwrap(shelf.list.cardLooks.first)

        let isRenamed = await shelf.rename(look: look, to: "Fur")

        XCTAssertTrue(isRenamed)
        XCTAssertEqual(shelf.list.cardLooks.map(Skin.name(of:)), ["Fur", "Look 2"])
        XCTAssertEqual(panel?.cardLook, "Fur")
        XCTAssertEqual(panel?.cardLooks, ["calendar": .worn("Look 2")])
        let isTaken = await shelf.rename(look: look, to: "Look 2")
        XCTAssertFalse(isTaken)
    }

    func testADeletedLookLeavesEachSpotThatWoreItOnTheLookOfAllSpots() async throws {
        let shelf = shelf()
        await shelf.aim(at: .card("weather"))
        await shelf.newLook()
        await shelf.aim(at: .everyCard)
        await shelf.newLook()
        let gone = try XCTUnwrap(shelf.list.cardLooks.first)

        await shelf.delete(look: gone)

        XCTAssertEqual(shelf.list.cardLooks.map(Skin.name(of:)), ["Look 2"])
        XCTAssertFalse(FileManager.default.fileExists(atPath: gone.path))
        XCTAssertEqual(panel?.cardLooks, [:])
        XCTAssertEqual(panel?.cardLook, "Look 2")
    }

    func testADeletedDraftLeavesTheSkinThatIsWorn() async throws {
        let shelf = shelf()
        await shelf.newSkin()
        let draft = try XCTUnwrap(shelf.skin).folder
        await shelf.newSkin()
        let worn = try XCTUnwrap(shelf.skin).folder

        await shelf.delete(skin: draft)

        XCTAssertEqual(shelf.list.drafts, [worn])
        XCTAssertEqual(config.read().skin, worn.path)
        await shelf.delete(skin: worn)
        XCTAssertEqual(shelf.list.drafts, [])
        XCTAssertNil(config.read().skin)
    }

    func testAStickerIsCopiedIntoTheSkinAndKeptOnSave() async throws {
        let shelf = shelf()
        _ = await shelf.take(try picture())
        let eyes = try picture("eyes.png")

        let isAdded = await shelf.addSticker(eyes)
        await shelf.save()

        let skin = try XCTUnwrap(shelf.skin)
        XCTAssertTrue(isAdded)
        XCTAssertEqual(skin.stickers.map(\.picture.lastPathComponent), ["eyes.png"])
        XCTAssertTrue(FileManager.default.fileExists(atPath: skin.folder.appendingPathComponent("eyes.png").path))
        XCTAssertEqual(try Skin(folder: skin.folder).stickers, skin.stickers)
    }

    func testAStickerOfAnySkinIsOfferedAgainOnce() async throws {
        let shelf = shelf()
        _ = await shelf.take(try picture())
        _ = await shelf.addSticker(try picture("horn.png"))
        _ = await shelf.addSticker(try picture("horn.png"))
        await shelf.save()

        await shelf.aim(at: .card("calendar"))

        XCTAssertEqual(shelf.list.stickers.map { SkinList.root(of: $0) }, ["horn"])
    }

    func testAStickerWithNoSkinMakesASkinOfStickersAloneAndWearsIt() async throws {
        let shelf = shelf()

        let isAdded = await shelf.addSticker(try picture("fish.png"), part: .cards)
        await shelf.save()

        let skin = try XCTUnwrap(shelf.skin)
        XCTAssertTrue(isAdded)
        XCTAssertNil(skin.picture)
        XCTAssertEqual(skin.folder.lastPathComponent, "fish.skin")
        XCTAssertEqual(try Skin(folder: skin.folder).stickers.map(\.id), ["fish.png"])
        XCTAssertEqual(config.read().skin, skin.folder.path)
    }

    func testAPictureIsWornBeforeItsWordsAreFoundAndTheWordsThenChooseItsMaterial() async throws {
        let (gate, open) = AsyncStream<Void>.makeStream()
        let shelf = SkinShelf(folder: root.appendingPathComponent("skins"), looks: looks, config: config, pause: .seconds(600), labels: { _ in
            for await _ in gate { break }
            return ["wool": 0.9]
        }, wear: { self.worn.append($0) })
        _ = await shelf.addSticker(try picture("fish.png"))

        let isWorn = await shelf.wear(picture: try picture())

        XCTAssertTrue(isWorn)
        XCTAssertNotNil(shelf.skin?.picture)
        XCTAssertNotEqual(shelf.skin?.material, .soft)
        open.yield()
        try await wait("the words to choose a soft material") { shelf.skin?.material == .soft }
    }

    func testAChangeMadeBeforeThePictureWordsArriveKeepsItsMaterial() async throws {
        let (gate, open) = AsyncStream<Void>.makeStream()
        let shelf = SkinShelf(folder: root.appendingPathComponent("skins"), looks: looks, config: config, pause: .seconds(600), labels: { _ in
            for await _ in gate { break }
            return ["wool": 0.9]
        }, wear: { self.worn.append($0) })
        _ = await shelf.addSticker(try picture("fish.png"))
        _ = await shelf.wear(picture: try picture())
        var next = try XCTUnwrap(shelf.skin)
        next.material = .liquid
        shelf.change(next)

        open.yield()
        open.finish()
        await shelf.settle()

        XCTAssertEqual(shelf.skin?.material, .liquid)
    }

    func testEachPhotoWornOnceStaysInThePhotosButAStickerDoesNot() async throws {
        let shelf = shelf()
        _ = await shelf.addSticker(try picture("fish.png"))
        _ = await shelf.wear(picture: try picture("Sea.png"))
        await shelf.refresh()
        shelf.takeOffPicture()
        _ = await shelf.wear(picture: try picture("Moss.png"))
        await shelf.refresh()

        XCTAssertEqual(shelf.list.photos.map { $0.deletingPathExtension().lastPathComponent }, ["Moss", "Sea"])
    }

    func testACopyOfAStickerAndARemovedOneStayOutOfThePhotos() async throws {
        let shelf = shelf()
        _ = await shelf.take(try picture())
        _ = await shelf.addSticker(try picture("fish.png"))
        _ = await shelf.addSticker(try picture("fish.png"))
        _ = await shelf.addSticker(try picture("horn.png"))
        var next = try XCTUnwrap(shelf.skin)
        next.remove(sticker: next.stickers[0].id)
        shelf.change(next)
        await shelf.save()
        await shelf.refresh()

        XCTAssertEqual(shelf.list.photos.map { $0.deletingPathExtension().lastPathComponent }, ["photo"])
    }

    func testAPictureTriedWhileHeldIsShownButNotStoredUntilItIsKept() async throws {
        let shelf = shelf()
        _ = await shelf.take(try picture())
        await shelf.save()
        let folder = try XCTUnwrap(shelf.skin?.folder)
        let first = try XCTUnwrap(shelf.skin?.picture?.lastPathComponent)

        await shelf.hold()
        _ = await shelf.wear(picture: try picture("Sea.png"))
        await shelf.refresh()
        XCTAssertEqual(shelf.skin?.picture?.lastPathComponent, "Sea.png")
        XCTAssertEqual(try Skin(folder: folder).picture?.lastPathComponent, first)

        shelf.release(keeps: false)
        await shelf.save()
        XCTAssertEqual(shelf.skin?.picture?.lastPathComponent, first)
        XCTAssertEqual(try Skin(folder: folder).picture?.lastPathComponent, first)

        await shelf.hold()
        _ = await shelf.wear(picture: try picture("Moss.png"))
        shelf.release(keeps: true)
        await shelf.save()
        XCTAssertEqual(try Skin(folder: folder).picture?.lastPathComponent, "Moss.png")
    }

    func testAStickerRemovedFromEveryLookStaysAStickerAndNeverBecomesAPhoto() async throws {
        let shelf = shelf()
        _ = await shelf.take(try picture())
        _ = await shelf.addSticker(try picture("snow.png"))
        var next = try XCTUnwrap(shelf.skin)
        next.remove(sticker: next.stickers[0].id)
        shelf.change(next)
        await shelf.save()
        await shelf.refresh()

        XCTAssertEqual(shelf.list.photos.map { $0.deletingPathExtension().lastPathComponent }, ["photo"])
        XCTAssertEqual(shelf.list.stickers.map { $0.deletingPathExtension().lastPathComponent }, ["snow"])
    }

    func testAGifLeftInALookByAnOldStickerStaysOutOfThePhotos() async throws {
        let shelf = shelf()
        _ = await shelf.take(try picture())
        await shelf.save()
        let folder = try XCTUnwrap(shelf.skin?.folder)
        try folder.appendingPathComponent("fish 2.gif").writePicture(kind: .gif)
        await shelf.refresh()

        XCTAssertEqual(shelf.list.photos.map { $0.deletingPathExtension().lastPathComponent }, ["photo"])
    }

    func testAMovingPictureWornOnceStaysInThePhotosAndNeverInTheStickers() async throws {
        let shelf = shelf()
        _ = await shelf.take(try picture())
        _ = await shelf.wear(picture: try picture("snow.gif"))
        _ = await shelf.wear(picture: try picture("Sea.png"))
        await shelf.save()
        await shelf.refresh()

        XCTAssertEqual(shelf.list.photos.map(\.lastPathComponent).sorted(), ["Sea.png", "photo.png", "snow.gif"])
        XCTAssertEqual(shelf.list.stickers, [])
    }

    func testAStickerAddedAgainFromYourStickersStaysOneTileThere() async throws {
        let shelf = shelf()
        _ = await shelf.take(try picture())
        _ = await shelf.addSticker(try picture("snow 3.gif"))
        await shelf.refresh()
        for _ in 0..<2 {
            _ = await shelf.addSticker(try XCTUnwrap(shelf.list.stickers.first))
            await shelf.refresh()
        }

        XCTAssertEqual(shelf.skin?.stickers.count, 3)
        XCTAssertEqual(shelf.list.stickers.count, 1)
    }

    func testAStickerMovedToTheTrashLeavesYourStickersTheDiskAndEveryLookThatWoreIt() async throws {
        let shelf = shelf()
        _ = await shelf.addSticker(try picture("horn.png"), part: .cards)
        _ = await shelf.addSticker(try picture("Moss.png"), part: .cards)
        await shelf.refresh()
        let horn = try XCTUnwrap(shelf.list.stickers.first { $0.lastPathComponent.hasPrefix("horn") })

        await shelf.trash(sticker: horn)

        XCTAssertEqual(shelf.list.stickers.map { $0.deletingPathExtension().lastPathComponent }, ["Moss"])
        XCTAssertFalse(FileManager.default.fileExists(atPath: horn.path))
        XCTAssertEqual(shelf.skin?.stickers.map { $0.picture.deletingPathExtension().lastPathComponent }, ["Moss"])
        let folder = try XCTUnwrap(shelf.skin?.folder)
        XCTAssertEqual(try Skin(folder: folder).stickers.count, 1)
    }

    func testAPhotoMovedToTheTrashLeavesYourPicturesAndTheDisk() async throws {
        let shelf = shelf()
        _ = await shelf.take(try picture())
        _ = await shelf.wear(picture: try picture("Sea.png"))
        _ = await shelf.wear(picture: try picture("Moss.png"))
        await shelf.refresh()
        let sea = try XCTUnwrap(shelf.list.photos.first { $0.lastPathComponent == "Sea.png" })

        await shelf.trash(photo: sea)

        XCTAssertFalse(shelf.list.photos.contains { $0.lastPathComponent == "Sea.png" })
        XCTAssertFalse(FileManager.default.fileExists(atPath: sea.path))
        XCTAssertEqual(shelf.skin?.picture?.lastPathComponent, "Moss.png")
    }

    func testThePictureThePanelWearsMovedToTheTrashGivesThePanelTheDefaultLook() async throws {
        let shelf = shelf()
        _ = await shelf.take(try picture())
        let worn = try XCTUnwrap(shelf.skin?.picture)

        await shelf.trash(photo: worn)

        XCTAssertFalse(FileManager.default.fileExists(atPath: worn.path))
        XCTAssertNil(panel)
        XCTAssertNil(shelf.panel)
        XCTAssertTrue(shelf.list.photos.isEmpty)
    }

    func testThePictureASpotWearsMovedToTheTrashGivesTheSpotTheDefaultLook() async throws {
        let shelf = shelf()
        await shelf.aim(at: LookTarget("weather"))
        _ = await shelf.wear(picture: try picture("Sea.png"))
        await shelf.refresh()
        XCTAssertNotNil(panel?.cardLooks["weather"])
        let worn = try XCTUnwrap(shelf.skin?.picture)

        await shelf.trash(photo: worn)

        XCTAssertNil(panel?.cardLooks["weather"])
        XCTAssertNil(shelf.skin)
        XCTAssertFalse(FileManager.default.fileExists(atPath: worn.path))
    }

    func testThePictureBeingTriedMovedToTheTrashTakesTheTryBackToThePictureWornBefore() async throws {
        let shelf = shelf()
        _ = await shelf.take(try picture("Sea.png"))
        let before = try XCTUnwrap(shelf.skin?.picture)
        await shelf.hold()
        _ = await shelf.wear(picture: try picture("Me.png"))

        await shelf.trash(photo: try XCTUnwrap(shelf.skin?.picture))

        XCTAssertEqual(shelf.skin?.picture, before)
        shelf.release(keeps: false)
        XCTAssertEqual(shelf.skin?.picture, before)
    }

    func testThePictureBeingTriedAndWornBeforeMovedToTheTrashEndsOnTheDefaultLook() async throws {
        let shelf = shelf()
        _ = await shelf.take(try picture("Sea.png"))
        await shelf.hold()
        _ = await shelf.wear(picture: try picture("photo.png"))

        await shelf.trash(photo: try XCTUnwrap(shelf.skin?.picture))
        shelf.release(keeps: false)
        await shelf.save()

        XCTAssertNil(shelf.skin?.picture)
        XCTAssertNil(panel?.picture)
    }

    func testAPictureAddedFromAnOldFileIsTheNewestOfYourPictures() async throws {
        let shelf = shelf()
        _ = await shelf.take(try picture())
        _ = await shelf.wear(picture: try picture("Sea.png"))
        let old = try picture("Old.png")
        try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSince1970: 0)], ofItemAtPath: old.path)

        _ = await shelf.wear(picture: old)
        await shelf.refresh()

        XCTAssertEqual(shelf.list.photos.first?.lastPathComponent, "Old.png")
    }

    func testCopiesOfStockPicturesTakeNoPlaceInYourPictures() async throws {
        let shelf = shelf()
        _ = await shelf.take(try picture("Mine.png"))
        let folder = try XCTUnwrap(shelf.skin?.folder)
        let stock = (1...SkinShelf.recentLimit).map { URL(fileURLWithPath: "/app/Pictures/Openspot \($0).jpeg") }
        for item in stock {
            let copy = folder.appendingPathComponent("\(item.deletingPathExtension().lastPathComponent) 2.jpeg")
            try copy.writePicture()
            SkinFileKind.picture.mark(copy)
        }

        let list = SkinList.read(skins: root.appendingPathComponent("skins"), looks: looks, with: shelf.panel, limit: SkinShelf.recentLimit, stock: stock)

        XCTAssertEqual(list.photos.map(\.lastPathComponent), ["photo.png"])
    }

    func testTheStickerAddedLastIsTheFirstOfYourStickers() async throws {
        let shelf = shelf()
        _ = await shelf.take(try picture())
        for index in 0...SkinShelf.recentLimit {
            _ = await shelf.addSticker(try picture("sticker \(index)a.png"))
        }
        await shelf.refresh()

        XCTAssertEqual(shelf.list.stickers.first?.lastPathComponent, "sticker \(SkinShelf.recentLimit)a.png")
        XCTAssertEqual(shelf.list.stickers.count, SkinShelf.recentLimit)
    }

    func testTryingPicturesInTurnKeepsOneCopyOfEachAndTheChosenSettings() async throws {
        let shelf = shelf()
        _ = await shelf.take(try picture("Sea.png"))
        var chosen = try XCTUnwrap(shelf.skin)
        chosen.material = .hard
        shelf.change(chosen)

        _ = await shelf.wear(picture: try picture("Moss.png"))
        _ = await shelf.wear(picture: try picture("Sea.png"))
        await shelf.refresh()
        let moss = try XCTUnwrap(shelf.list.photos.first { $0.lastPathComponent == "Moss.png" })
        _ = await shelf.wear(picture: moss)
        await shelf.refresh()

        XCTAssertEqual(shelf.list.photos.map(\.lastPathComponent).sorted(), ["Moss.png", "Sea.png", "photo.png"])
        XCTAssertEqual(shelf.skin?.picture, moss)
        XCTAssertEqual(shelf.skin?.material, .hard)
    }

    func testAPictureAddedToASkinOfStickersKeepsItsStickers() async throws {
        let shelf = shelf()
        _ = await shelf.addSticker(try picture("fish.png"))
        let folder = try XCTUnwrap(shelf.skin?.folder)

        let isWorn = await shelf.wear(picture: try picture())
        await shelf.save()

        let skin = try XCTUnwrap(shelf.skin)
        XCTAssertTrue(isWorn)
        XCTAssertEqual(skin.folder, folder)
        XCTAssertEqual(skin.picture?.deletingLastPathComponent(), folder)
        XCTAssertEqual(skin.stickers.map(\.id), ["fish.png"])
        XCTAssertEqual(try Skin(folder: folder).picture?.lastPathComponent, skin.picture?.lastPathComponent)

        shelf.takeOffPicture()
        await shelf.save()
        XCTAssertNil(try Skin(folder: folder).picture)
    }

    func testAPhotoBecomesAStickerOfItsSubjectAlone() async throws {
        let shelf = SkinShelf(folder: root.appendingPathComponent("skins"), looks: looks, config: config, pause: .seconds(600), labels: { _ in [:] }, wear: { _ in }, lift: { picture, place in
            (try? FileManager.default.copyItem(at: picture, to: place)) != nil
        })
        _ = await shelf.take(try picture())
        let photo = root.appendingPathComponent("grinch.jpg")
        try photo.writePicture(kind: .jpeg)

        _ = await shelf.addSticker(photo)

        XCTAssertEqual(shelf.skin?.stickers.map(\.picture.lastPathComponent), ["grinch.png"])
    }

    func testAStickerLosesItsBackgroundAndKeepsItsPlace() async throws {
        let shelf = SkinShelf(folder: root.appendingPathComponent("skins"), looks: looks, config: config, pause: .seconds(600), labels: { _ in [:] }, wear: { _ in }, lift: { picture, place in
            (try? FileManager.default.copyItem(at: picture, to: place)) != nil
        })
        _ = await shelf.take(try picture())
        _ = await shelf.addSticker(try picture("fish.png"), part: .panel, x: 0.3, y: 0.6)
        var fish = try XCTUnwrap(shelf.skin?.stickers.first)
        fish.depth = .inside
        var skin = try XCTUnwrap(shelf.skin)
        skin.put(fish)
        shelf.change(skin)

        let cut = await shelf.cutBackground(of: "fish.png")

        let sticker = try XCTUnwrap(shelf.skin?.stickers.first)
        XCTAssertEqual(cut, "fish 2.png")
        XCTAssertTrue(FileManager.default.fileExists(atPath: sticker.picture.path))
        XCTAssertEqual(sticker.picture.lastPathComponent, "fish 2.png")
        XCTAssertEqual([sticker.part, sticker.x, sticker.y, sticker.depth] as [AnyHashable], [SkinSticker.Part.panel, 0.3, 0.6, SkinSticker.Depth.inside] as [AnyHashable])
    }

    func testABackgroundThatCannotBeCutLeavesTheStickerAndSaysSo() async throws {
        let shelf = shelf()
        _ = await shelf.take(try picture())
        _ = await shelf.addSticker(try picture("fish.png"))

        let cut = await shelf.cutBackground(of: "fish.png")

        XCTAssertNil(cut)
        XCTAssertEqual(shelf.skin?.stickers.map(\.id), ["fish.png"])
        XCTAssertEqual(shelf.fault, "Openspot found no subject to cut out of fish.png.")
    }

    func testTwoPicturesOfOneNameMakeTwoSkins() async throws {
        let shelf = shelf(), photo = try picture()
        _ = await shelf.take(photo)
        _ = await shelf.take(photo)

        XCTAssertEqual(shelf.list.drafts.map(Skin.name(of:)), ["Blue fur 2", "Blue fur"])
    }

    func testAChangeShowsAtOnceAndIsKeptOnSave() async throws {
        let shelf = shelf()
        _ = await shelf.take(try picture())
        var next = try XCTUnwrap(shelf.skin)
        next[.fluffiness] = 12
        next.lay = .panel
        shelf.change(next)

        XCTAssertEqual(shelf.skin, next)
        XCTAssertNotEqual(try Skin(folder: next.folder), next)

        await shelf.save()
        XCTAssertEqual(worn.last, next)
        XCTAssertEqual(try Skin(folder: next.folder)[.fluffiness], 12)
        XCTAssertEqual(try Skin(folder: next.folder).lay, .panel)
    }

    func testAReadThatEndsAfterAChangeKeepsTheChange() async throws {
        let shelf = shelf()
        _ = await shelf.take(try picture())
        var next = try XCTUnwrap(shelf.skin)
        let cat = next.folder.appendingPathComponent("Cat.png")
        try cat.writePicture()
        next.wear(cat, guess: nil)

        let reading = Task { await shelf.read() }
        shelf.change(next)
        await reading.value

        XCTAssertEqual(shelf.skin, next)
        await shelf.save()
        XCTAssertEqual(try Skin(folder: next.folder).picture?.lastPathComponent, "Cat.png")
    }

    func testAPickKeepsTheChangesOfTheSkinItLeaves() async throws {
        let shelf = shelf()
        _ = await shelf.take(try picture("One.png"))
        let one = try XCTUnwrap(shelf.skin)
        _ = await shelf.take(try picture("Two.png"))
        var two = try XCTUnwrap(shelf.skin)
        two[.density] = 1.5
        shelf.change(two)

        await shelf.pick(one.folder)

        XCTAssertEqual(shelf.skin, one)
        XCTAssertEqual(try Skin(folder: two.folder)[.density], 1.5)
        XCTAssertEqual(config.read().skin, one.folder.path)
    }

    func testResetGivesTheNumbersOfTheGuessBackAndKeepsTheMaterial() async throws {
        let shelf = shelf()
        _ = await shelf.take(try picture())
        let first = try XCTUnwrap(shelf.skin)
        var next = first
        next[.fluffiness] = 13
        next[.x] = 0.2
        next.material = .hard
        shelf.change(next)

        await shelf.reset()

        var expected = first
        expected.material = .hard
        XCTAssertEqual(shelf.skin, expected)
    }

    func testNoSkinKeepsTheFolder() async throws {
        let shelf = shelf()
        _ = await shelf.take(try picture())

        await shelf.takeOff()

        XCTAssertNil(shelf.skin)
        XCTAssertNil(config.read().skin)
        XCTAssertNil(try XCTUnwrap(worn.last))
        XCTAssertEqual(shelf.list.drafts.map(Skin.name(of:)), ["Blue fur"])
    }

    func testAFileThatIsNoPictureLeavesNothing() async throws {
        let shelf = shelf(), text = root.appendingPathComponent("notes.png")
        try Data("text".utf8).write(to: text)

        let isTaken = await shelf.take(text)

        XCTAssertFalse(isTaken)
        XCTAssertEqual(shelf.fault, "Openspot cannot read the picture notes.png.")
        XCTAssertNil(shelf.skin)
        XCTAssertFalse(FileManager.default.fileExists(atPath: root.appendingPathComponent("skins").path))
    }

    func testReadShowsTheWornSkinAlsoFromAnotherFolder() async throws {
        let other = root.appendingPathComponent("Mine.skin")
        try FileManager.default.createDirectory(at: other, withIntermediateDirectories: true)
        try other.appendingPathComponent("fur.png").writePicture()
        try "picture = \"fur.png\"\n".write(to: other.appendingPathComponent("skin.toml"), atomically: true, encoding: .utf8)
        try config.change { $0.set(skin: other.path) }
        let shelf = shelf()

        await shelf.read()

        XCTAssertEqual(shelf.list.drafts.map(Skin.name(of:)), ["Mine"])
        XCTAssertEqual(shelf.skin?.picture?.lastPathComponent, "fur.png")
        XCTAssertFalse(shelf.canDelete)
    }

    func testASavedSkinStaysApartFromTheDrafts() async throws {
        let shelf = shelf()
        _ = await shelf.take(try picture("Cow.png"))
        _ = await shelf.take(try picture("Tar.png"))

        await shelf.keep(true)

        let tar = try XCTUnwrap(shelf.skin)
        XCTAssertTrue(tar.saved)
        XCTAssertEqual(shelf.list.saved.map(Skin.name(of:)), ["Tar"])
        XCTAssertEqual(shelf.list.drafts.map(Skin.name(of:)), ["Cow"])
        XCTAssertTrue(try Skin(folder: tar.folder).saved)

        let again = self.shelf()
        await again.read()
        XCTAssertEqual(again.list.saved.map(Skin.name(of:)), ["Tar"])
        XCTAssertEqual(again.list.drafts.map(Skin.name(of:)), ["Cow"])
    }

    func testTheLooksStayApartFromTheSkinsAndTheirDrafts() async throws {
        let shelf = shelf()
        _ = await shelf.take(try picture("All.png"))
        await shelf.keep(true)

        await shelf.aim(at: .card("weather"))
        _ = await shelf.wear(picture: try picture("Water.png"))
        await shelf.save()

        XCTAssertEqual(shelf.list.saved.map(\.lastPathComponent), ["All.skin"])
        XCTAssertEqual(shelf.list.drafts, [])
        XCTAssertEqual(shelf.list.cardLooks.map(\.lastPathComponent), ["Look 1.look"])
    }

    func testASkinTakenOutOfTheSavedGoesBackToTheDrafts() async throws {
        let shelf = shelf()
        _ = await shelf.take(try picture("Cow.png"))
        await shelf.keep(true)

        await shelf.keep(false)

        XCTAssertEqual(shelf.list.saved, [])
        XCTAssertEqual(shelf.list.drafts.map(Skin.name(of:)), ["Cow"])
        XCTAssertFalse(try XCTUnwrap(shelf.skin).saved)
    }

    func testTheDraftsHoldOnlyTheNewestAndTheOlderStayOnDisk() async throws {
        let shelf = shelf(), count = SkinShelf.recentLimit + 2
        for number in 1...count { _ = await shelf.take(try picture("Skin \(number).png")) }

        XCTAssertEqual(shelf.list.drafts.count, SkinShelf.recentLimit)
        XCTAssertEqual(shelf.list.drafts.first.map(Skin.name(of:)), "Skin \(count)")
        let all = try FileManager.default.contentsOfDirectory(atPath: root.appendingPathComponent("skins").path).filter { $0.hasSuffix(".skin") }
        XCTAssertEqual(all.count, count)
    }
}
