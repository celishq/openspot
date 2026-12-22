import UniformTypeIdentifiers
import XCTest
@testable import OpenspotCore

@MainActor
final class ThemeShelfTests: XCTestCase {
    private var root = URL(fileURLWithPath: "/")
    private var worn: [Skin?] = []
    private var spots: [[String: Skin]] = []

    override func setUp() async throws {
        root = try temporaryFolder()
        worn = []
        spots = []
        try write("Mine", "[dark]\nink = \"#FF0000\"\n")
        try config.change { $0.set(theme: "Mine") }
    }

    private var config: ConfigFile { ConfigFile(url: root.appendingPathComponent("config.toml")) }

    private var themes: ThemeFolder { ThemeFolder(config: config, builtIn: Repo.theme) }

    private var disk: ThemeSurfaces { themes.readSurfaces() }

    private func write(_ name: String, _ text: String) throws {
        let folder = root.appendingPathComponent("themes/\(name).theme")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try text.write(to: folder.appendingPathComponent("theme.toml"), atomically: true, encoding: .utf8)
    }

    private func shelf(at target: LookTarget = .panel, labels: @escaping @Sendable (URL) async -> [String: Double] = { _ in [:] }, lift: @escaping @Sendable (URL, URL) async -> Bool = { _, _ in false }) async -> ThemeShelf {
        let themes = themes
        let shelf = ThemeShelf(
            themes: { themes },
            library: PictureLibrary(folder: root.appendingPathComponent("library"), stock: []),
            pause: .seconds(600), labels: labels,
            wear: { self.worn.append($0) }, wearSpots: { self.spots.append($0) },
            lift: lift, trash: { try FileManager.default.removeItem(at: $0) }
        )
        await shelf.read()
        await shelf.aim(at: target)
        return shelf
    }

    private func picture(_ name: String, kind: UTType = .png) throws -> URL {
        let url = root.appendingPathComponent(name)
        try url.writePicture(width: 40 + name.utf8.reduce(0) { ($0 * 31 + Int($1)) % 61 }, kind: kind)
        return url
    }

    private func names(_ urls: [URL]) -> [String] {
        urls.map(\.lastPathComponent)
    }

    func testAPictureIsWornFromACopyInTheThemeAndStaysInTheLibrary() async throws {
        let shelf = await shelf(labels: { _ in ["wool": 0.9] })

        let isWorn = await shelf.wear(picture: try picture("fur.png"))
        await shelf.settle()
        await shelf.save()
        await shelf.refresh()

        XCTAssertTrue(isWorn)
        XCTAssertEqual(shelf.skin?.material, .soft)
        XCTAssertEqual(worn.last??.picture, shelf.skin?.picture)
        XCTAssertEqual(disk.panel, shelf.skin)
        XCTAssertEqual(disk.panel?.picture?.deletingLastPathComponent().standardizedFileURL, disk.pictures.standardizedFileURL)
        XCTAssertEqual(names(shelf.list.photos), ["fur.png"])
        XCTAssertEqual(themes.read().colours.dark.ink, ThemeColor(text: "#FF0000"))
    }

    func testANewThemeWearsNoPictureButOffersEveryPictureAndSticker() async throws {
        let shelf = await shelf()
        _ = await shelf.wear(picture: try picture("fur.png"))
        _ = await shelf.addSticker(try picture("horn.png"))
        await shelf.save()

        _ = try themes.make(named: "New Look")
        await shelf.read()

        XCTAssertNil(shelf.skin?.picture)
        XCTAssertEqual(shelf.skin?.stickers, [])
        XCTAssertEqual(names(shelf.list.photos), ["fur.png"])
        XCTAssertEqual(names(shelf.list.stickers), ["horn.png"])
    }

    func testAChangeShowsAtOnceAndReachesTheDiskOnASave() async throws {
        let shelf = await shelf()
        var next = try XCTUnwrap(shelf.skin)
        next.material = .liquid

        shelf.change(next)
        XCTAssertEqual(worn.last??.material, .liquid)
        XCTAssertNil(disk.panel)

        await shelf.save()
        XCTAssertEqual(disk.panel?.material, .liquid)
    }

    func testAReadThatEndsAfterAChangeKeepsTheChange() async throws {
        let shelf = await shelf()
        var next = try XCTUnwrap(shelf.skin)
        next.material = .liquid

        async let read: Void = shelf.read()
        shelf.change(next)
        await read

        XCTAssertEqual(shelf.skin?.material, .liquid)
    }

    func testTheFirstChangeOfASpotMakesItsLevelAndFollowTakesItAway() async throws {
        let shelf = await shelf(at: .card("weather"))
        var shown: [String] = []
        shelf.show = { id, _ in shown.append(id) }
        XCTAssertTrue(shelf.follows)
        var next = try XCTUnwrap(shelf.skin)
        next.material = .hard

        shelf.change(next)
        await shelf.save()

        XCTAssertEqual(shown, ["weather"])
        XCTAssertFalse(shelf.follows)
        XCTAssertEqual(disk.own, ["weather"])
        XCTAssertEqual(spots.last?["weather"]?.material, .hard)
        XCTAssertNil(disk.panel)

        await shelf.follow()
        XCTAssertTrue(shelf.follows)
        XCTAssertEqual(disk.own, [])
        XCTAssertEqual(spots.last, [:])
    }

    func testASpotThatTakesThePanelsPictureShowsTheNextOneOfThePanelToo() async throws {
        let shelf = await shelf(at: .card("weather"))
        await shelf.newLevel()
        await shelf.aim(at: .panel)

        _ = await shelf.wear(picture: try picture("fur.png"))

        XCTAssertEqual(spots.last?["weather"]?.picture, shelf.skin?.picture)
        XCTAssertNotNil(shelf.skin?.picture)
    }

    func testOneSizeStartsFromTheSpotAndTheOtherSizesKeepIt() async throws {
        let shelf = await shelf(at: .card("weather"))
        _ = await shelf.addSticker(try picture("snow.png"), part: .cards, x: 0.2, y: 0.3)
        let wide = LookTarget.card("weather", on: .card(.wide))
        await shelf.aim(at: wide)
        XCTAssertTrue(shelf.follows)
        var next = try XCTUnwrap(shelf.skin)
        let snow = try XCTUnwrap(next.stickers.first)
        var moved = snow
        moved.x = 0.8
        next.stickers[0] = snow.fitting(moved, on: .card(.wide))

        shelf.change(next)
        await shelf.save()

        XCTAssertEqual(disk.own, ["weather", "weather@wide"])
        XCTAssertEqual(disk.skin(of: wide).stickers.first?.on(.wide).x, 0.8)
        XCTAssertEqual(disk.skin(of: .card("weather")).stickers.first?.on(.wide).x, 0.2)

        await shelf.dropSizes(of: "weather")
        XCTAssertEqual(disk.own, ["weather"])
        XCTAssertTrue(shelf.follows)
    }

    func testLevelsPutBackAreWrittenAsTheyWere() async throws {
        let shelf = await shelf(at: .card("weather"))
        var next = try XCTUnwrap(shelf.skin)
        next.material = .hard
        shelf.change(next)
        await shelf.save()
        let before = shelf.levels(of: "weather")
        await shelf.aim(at: .card("weather", on: .card(.wide)))
        await shelf.newLevel()

        await shelf.restore(before, of: "weather")

        XCTAssertEqual(disk.own, ["weather"])
        XCTAssertEqual(disk.skin(of: .card("weather")).material, .hard)
    }

    func testAStickerAddedOnOneSizeShowsOnThatSizeAlone() async throws {
        let shelf = await shelf(at: .card("weather"))

        _ = await shelf.addSticker(try picture("horn.png"), part: .cards, x: 0.2, y: 0.3, on: .card(.small))

        let horn = try XCTUnwrap(shelf.skin?.stickers.first)
        XCTAssertFalse(horn.on(.small).hidden)
        XCTAssertTrue(SpotSize.all.filter { $0 != .small }.allSatisfy { horn.on($0).hidden })
        XCTAssertTrue(horn.on(LookFrame.sheet).hidden)
    }

    func testAStickerOfTheWindowAndOneOfTheMenuEachKeepTheirPlaceThroughASave() async throws {
        let shelf = await shelf(at: .card("weather"))
        _ = await shelf.addSticker(try picture("snow.png"), part: .cards, x: 0.2, y: 0.3, on: .sheet)
        _ = await shelf.addSticker(try picture("horn.png"), part: .cards, x: 0.7, y: 0.8, on: .menu)
        await shelf.save()

        let kept = disk.skin(of: .card("weather"))
        XCTAssertEqual(kept.framed(on: [.sheet]).map(\.id), ["snow.png@sheet"])
        XCTAssertEqual(kept.framed(on: [.menu]).map(\.id), ["horn.png@menu"])
        XCTAssertEqual(kept.framed(on: [.menu]).first?.sticker.x, 0.7)
    }

    func testEachStickerIsListedOncePerFrameAndLeavesWithItsLastFrame() async throws {
        let shelf = await shelf(at: .card("weather"))
        _ = await shelf.addSticker(try picture("snow.png"), part: .cards)
        _ = await shelf.addSticker(try picture("horn.png"), part: .cards, on: .card(.wide))
        var skin = try XCTUnwrap(shelf.skin)
        let frames: [LookFrame] = [.card(.small), .card(.wide)]
        XCTAssertEqual(skin.framed(on: frames).map(\.id), ["snow.png@small", "snow.png@wide", "horn.png@wide"])

        skin.remove(sticker: "snow.png", on: .card(.wide), of: frames)
        XCTAssertEqual(skin.framed(on: frames).map(\.id), ["snow.png@small", "horn.png@wide"])
        skin.remove(sticker: "snow.png", on: .card(.small), of: frames)
        XCTAssertEqual(skin.stickers.map(\.id), ["horn.png"])
    }

    func testOneStickerAddedAgainIsASecondStickerAndOneTile() async throws {
        let shelf = await shelf()
        _ = await shelf.addSticker(try picture("snow.gif", kind: .gif))
        await shelf.refresh()

        _ = await shelf.addSticker(try XCTUnwrap(shelf.list.stickers.first))
        await shelf.refresh()

        XCTAssertEqual(shelf.skin?.stickers.map(\.id), ["snow.gif", "snow 2.gif"])
        XCTAssertEqual(names(shelf.list.stickers), ["snow.gif"])
    }

    func testAMovingPictureStaysAPictureAndARemovedStickerStaysASticker() async throws {
        let shelf = await shelf()
        _ = await shelf.wear(picture: try picture("sea.gif", kind: .gif))
        _ = await shelf.addSticker(try picture("snow.png"))
        var next = try XCTUnwrap(shelf.skin)
        next.remove(sticker: "snow.png")
        shelf.change(next)
        await shelf.leave()
        await shelf.refresh()

        XCTAssertEqual(names(shelf.list.photos), ["sea.gif"])
        XCTAssertEqual(names(shelf.list.stickers), ["snow.png"])
    }

    func testTheTrashTakesAPictureFromTheLibraryAndLeavesTheThemeThatWearsIt() async throws {
        let shelf = await shelf()
        _ = await shelf.wear(picture: try picture("fur.png"))
        _ = await shelf.addSticker(try picture("horn.png"))
        await shelf.save()

        await shelf.trash(photo: try XCTUnwrap(shelf.list.photos.first))
        await shelf.trash(sticker: try XCTUnwrap(shelf.list.stickers.first))
        await shelf.leave()

        XCTAssertEqual(shelf.list, PictureLibrary.Shown())
        let kept = try XCTUnwrap(disk.panel)
        XCTAssertEqual(disk.faults, [])
        XCTAssertEqual(kept.picture?.lastPathComponent, "fur.png")
        XCTAssertEqual(kept.stickers.map(\.id), ["horn.png"])
    }

    func testLeavingDropsThePicturesThatWereOnlyTried() async throws {
        let shelf = await shelf()
        for name in ["fur.png", "sea.png"] { _ = await shelf.wear(picture: try picture(name)) }

        await shelf.leave()

        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: disk.pictures.path), ["sea.png"])
        XCTAssertEqual(Set(names(shelf.list.photos)).union(["fur.png"]), Set(names(PictureLibrary(folder: root.appendingPathComponent("library"), stock: []).read().photos)))
    }

    func testAPictureTriedWhileHeldIsStoredOnlyWhenItIsKept() async throws {
        let shelf = await shelf()
        _ = await shelf.wear(picture: try picture("fur.png"))
        await shelf.save()

        await shelf.hold()
        _ = await shelf.wear(picture: try picture("sea.png"))
        await shelf.refresh()
        XCTAssertEqual(shelf.skin?.picture?.lastPathComponent, "sea.png")
        XCTAssertEqual(disk.panel?.picture?.lastPathComponent, "fur.png")

        shelf.release(keeps: false)
        await shelf.save()
        XCTAssertEqual(disk.panel?.picture?.lastPathComponent, "fur.png")

        await shelf.hold()
        _ = await shelf.wear(picture: try picture("sea.png"))
        shelf.release(keeps: true)
        await shelf.save()
        XCTAssertEqual(disk.panel?.picture?.lastPathComponent, "sea.png")
    }

    func testATryMovesWithTheFocusAndLeavesTheFirstAsItWas() async throws {
        let shelf = await shelf(at: .card("weather", on: .card(.square)))
        await shelf.newLevel()
        await shelf.hold()
        _ = await shelf.wear(picture: try picture("sea.png"))

        await shelf.aim(at: .card("weather"))

        XCTAssertTrue(shelf.isHeld)
        XCTAssertEqual(shelf.skin?.picture?.lastPathComponent, "sea.png")
        shelf.release(keeps: true)
        await shelf.save()
        XCTAssertEqual(disk.skin(of: .card("weather")).picture?.lastPathComponent, "sea.png")
        XCTAssertNil(disk.levels["weather@square"]?.picture)
    }

    func testATriedPictureMovedToTheTrashTakesTheTryBack() async throws {
        let shelf = await shelf()
        _ = await shelf.wear(picture: try picture("fur.png"))
        await shelf.hold()
        _ = await shelf.wear(picture: try picture("sea.png"))
        await shelf.read()
        let sea = try XCTUnwrap(shelf.list.photos.first { $0.lastPathComponent == "sea.png" })

        await shelf.trash(photo: sea)

        XCTAssertEqual(shelf.skin?.picture?.lastPathComponent, "fur.png")
        XCTAssertEqual(names(shelf.list.photos), ["fur.png"])
    }

    func testAPictureIsWornBeforeItsWordsAreFoundAndAChangeMadeFirstKeepsItsMaterial() async throws {
        for isChanged in [false, true] {
            let (gate, open) = AsyncStream<Void>.makeStream()
            let shelf = await shelf(labels: { _ in
                for await _ in gate { break }
                return ["wool": 0.9]
            })
            shelf.takeOffPicture()
            _ = await shelf.wear(picture: try picture("fur.png"))
            XCTAssertNotEqual(shelf.skin?.material, .soft)
            if isChanged {
                var next = try XCTUnwrap(shelf.skin)
                next.material = .liquid
                shelf.change(next)
            }

            open.finish()
            await shelf.settle()

            XCTAssertEqual(shelf.skin?.material, isChanged ? .liquid : .soft)
        }
    }

    func testTheNextPictureKeepsTheChosenSettingsAndResetGivesTheGuessBack() async throws {
        let shelf = await shelf()
        _ = await shelf.wear(picture: try picture("fur.png"))
        await shelf.settle()
        let guess = try XCTUnwrap(shelf.skin)
        var chosen = guess
        chosen.material = .hard
        chosen[.waviness] = guess[.waviness] == 7 ? 5 : 7
        shelf.change(chosen)

        _ = await shelf.wear(picture: try picture("sea.png"))
        _ = await shelf.wear(picture: try picture("fur.png"))
        await shelf.settle()
        XCTAssertEqual(shelf.skin?.material, .hard)
        XCTAssertEqual(shelf.skin?[.waviness], chosen[.waviness])

        await shelf.reset()
        XCTAssertEqual(shelf.skin?[.waviness], guess[.waviness])
        XCTAssertEqual(shelf.skin?.material, .hard)
    }

    func testAPhotoBecomesAStickerOfItsSubject() async throws {
        let shelf = await shelf(lift: { (try? FileManager.default.copyItem(at: $0, to: $1)) != nil })

        _ = await shelf.addSticker(try picture("grinch.jpg", kind: .jpeg), part: .panel, x: 0.3, y: 0.6)

        XCTAssertEqual(shelf.skin?.stickers.map(\.id), ["grinch.png"])
    }

    func testARenamedStickerKeepsItsPlaceOnEveryLevelAndIsFoundByItsNameInTheLibrary() async throws {
        let shelf = await shelf()
        _ = await shelf.addSticker(try picture("IMG 1.png"), part: .cards, x: 0.2, y: 0.3)
        await shelf.aim(at: .card("weather"))
        var own = try XCTUnwrap(shelf.skin)
        own.stickers[0].x = 0.9
        shelf.change(own)

        let named = await shelf.rename(sticker: "IMG 1.png", to: " Pin/red ")

        XCTAssertEqual(named, "Pin-red.png")
        XCTAssertEqual(disk.panel?.stickers.map(\.id), ["Pin-red.png"])
        XCTAssertEqual(disk.panel?.stickers.first?.x, 0.2)
        XCTAssertEqual(disk.skin(of: .card("weather")).stickers.map(\.id), ["Pin-red.png"])
        XCTAssertEqual(disk.skin(of: .card("weather")).stickers.first?.x, 0.9)
        XCTAssertEqual(shelf.skin?.stickers.map(\.id), ["Pin-red.png"])
        XCTAssertEqual(worn.last??.stickers.map(\.id), ["Pin-red.png"])
        XCTAssertEqual(names(shelf.list.stickers), ["Pin-red.png"])
        XCTAssertTrue(FileManager.default.fileExists(atPath: disk.pictures.appendingPathComponent("Pin-red.png").path))
    }

    func testAStickerRenamedToATakenNameGetsANumberAndAnEmptyNameChangesNothing() async throws {
        let shelf = await shelf()
        _ = await shelf.addSticker(try picture("fish.png"))
        _ = await shelf.addSticker(try picture("horn.png"))

        let empty = await shelf.rename(sticker: "horn.png", to: "  ")
        let taken = await shelf.rename(sticker: "horn.png", to: "fish")
        let cased = await shelf.rename(sticker: "fish.png", to: "Fish")

        XCTAssertNil(empty)
        XCTAssertEqual(taken, "fish 2.png")
        XCTAssertEqual(cased, "Fish.png")
        XCTAssertEqual(disk.panel?.stickers.map(\.id), ["Fish.png", "fish 2.png"])
    }

    func testAFileThatIsNoPictureLeavesNothing() async throws {
        let shelf = await shelf(), file = root.appendingPathComponent("notes.png")
        try Data("text".utf8).write(to: file)

        let isWorn = await shelf.wear(picture: file)
        await shelf.refresh()

        XCTAssertFalse(isWorn)
        XCTAssertNil(shelf.skin?.picture)
        XCTAssertEqual(shelf.list.photos, [])
        XCTAssertEqual(shelf.fault, "Openspot cannot read the picture notes.png.")
    }

    func testTheFirstWriteOnABuiltInThemeMakesACopyAndSaysSoOnce() async throws {
        try config.change { $0.set(theme: "Openspot") }
        let shelf = await shelf()
        var copies: [String] = []
        shelf.tookCopy = { name, source in copies.append("\(source) > \(name)") }

        _ = await shelf.wear(picture: try picture("fur.png"))
        await shelf.save()
        shelf.takeOffPicture()
        await shelf.save()

        XCTAssertEqual(copies, ["Openspot > Openspot copy"])
        XCTAssertEqual(config.read().theme, "Openspot copy")
        XCTAssertFalse(disk.isBuiltIn)
    }

    func testAThemeFileOpenspotCannotReadIsNotWrittenOver() async throws {
        let shelf = await shelf()
        try write("Mine", "[dark\n")
        var next = try XCTUnwrap(shelf.skin)
        next.material = .hard

        shelf.change(next)
        await shelf.save()

        XCTAssertNotNil(shelf.fault)
        XCTAssertEqual(try String(contentsOf: root.appendingPathComponent("themes/Mine.theme/theme.toml"), encoding: .utf8), "[dark\n")
    }
}
