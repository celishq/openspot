import XCTest
@testable import OpenspotCore

final class SkinTests: XCTestCase {
    private func folder(_ text: String, picture: String? = "fur.png") throws -> URL {
        let folder = try temporaryFolder().appendingPathComponent("Fur.skin")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try text.write(to: folder.appendingPathComponent("skin.toml"), atomically: true, encoding: .utf8)
        if let picture { try Data("png".utf8).write(to: folder.appendingPathComponent(picture)) }
        return folder
    }

    private func reason(_ text: String, picture: String? = "fur.png") throws -> String? {
        do {
            _ = try Skin(folder: folder(text, picture: picture))
            return nil
        } catch {
            return (error as? SpotError)?.reason
        }
    }

    func testASkinNeedsOnlyItsPicture() throws {
        let place = try folder("picture = \"fur.png\"")
        let skin = try Skin(folder: place)

        XCTAssertEqual(skin.picture?.path, place.appendingPathComponent("fur.png").path)
        XCTAssertEqual(skin.material, .flat)
        XCTAssertEqual(skin.lay, .panel)
        XCTAssertEqual(skin[.zoom], 1)
        XCTAssertEqual(skin[.dim], 0.75)
    }

    func testASkinTakesItsMaterialItsLayAndItsNumbers() throws {
        let skin = try Skin(folder: folder("picture = \"fur.png\"\nmaterial = \"soft\"\nlay = \"pieces\"\nshape = 0.4\ntouch = 1\n"))

        XCTAssertEqual(skin.material, .soft)
        XCTAssertEqual(skin.lay, .pieces)
        XCTAssertEqual(skin[.shape], 0.4)
        XCTAssertEqual(skin[.touch], 1)
    }

    func testASkinKeepsTheThemeItWearsWithIt() throws {
        let place = try folder("picture = \"fur.png\"\ntheme = \"Dracula\"\n")
        var skin = try Skin(folder: place)
        XCTAssertEqual(skin.theme, "Dracula")

        skin.theme = "Dusk"
        try skin.write()

        XCTAssertEqual(try Skin(folder: place).theme, "Dusk")
        XCTAssertEqual(try reason("theme = 4\n"), "skin.toml: theme is the name of a theme, such as \"Dracula\".")
    }

    func testALookKeepsItsOwnColoursForLightAndDark() throws {
        let place = try folder("picture = \"fur.png\"\n[light]\ntext = \"#202020\"\n[dark]\nselection = \"#FF66AA\"\n")
        var skin = try Skin(folder: place)

        XCTAssertEqual(skin.colours.colour(.text, isDark: false)?.text, "#202020")
        XCTAssertNil(skin.colours.colour(.text, isDark: true))
        XCTAssertEqual(skin.colours.colour(.selection, isDark: true)?.text, "#FF66AA")

        skin.colours.set(.background, isDark: false, to: ThemeColor(text: "#FBF1C7"))
        try skin.write()
        XCTAssertEqual(try Skin(folder: place).colours, skin.colours)
    }

    func testALookRefusesAColourItDoesNotHave() throws {
        XCTAssertEqual(try reason("[light]\nborder = \"#202020\"\n"), "skin.toml: border is not a colour of a look. A look has text, selection and background.")
        XCTAssertEqual(try reason("[dark]\ntext = \"pink\"\n"), "skin.toml: dark.text is a colour, such as \"#1E66F5\".")
    }

    func testOnlyALiquidFlowsAndItsFlowIsHeldToTwoOnAGentleCurve() throws {
        let liquid = try Skin(folder: folder("picture = \"fur.png\"\nmaterial = \"liquid\"\nflow = 5\n"))
        let still = try Skin(folder: folder("picture = \"fur.png\"\nmaterial = \"liquid\"\nflow = 0\n"))
        let soft = try Skin(folder: folder("picture = \"fur.png\"\nmaterial = \"soft\"\nflow = 1\n"))

        XCTAssertEqual(liquid.flow, 2)
        XCTAssertEqual(still.flow, 0)
        XCTAssertEqual(soft.flow, 0)
        XCTAssertEqual(try Skin(folder: folder("picture = \"fur.png\"\nmaterial = \"liquid\"\n")).flow, 0.5)
    }

    func testASkinKeepsItsStickersWithTheirPartPlaceAndSize() throws {
        let place = try folder("picture = \"fur.png\"\n\n[[sticker]]\npicture = \"eyes.gif\"\nx = 0.3\ny = -2\nsize = 90\n")
        var skin = try Skin(folder: place)

        XCTAssertEqual(skin.stickers, [SkinSticker(picture: place.appendingPathComponent("eyes.gif"), part: .field, x: 0.3, y: -0.5, size: 90)])

        skin.stickers.append(SkinSticker(picture: place.appendingPathComponent("star.png"), part: .cards, x: 1, y: 1, size: 20))
        try skin.write()

        XCTAssertEqual(try Skin(folder: place).stickers, skin.stickers)
    }

    func testAHornStandsOutOfBothSidesBehindTheSkin() throws {
        let place = try folder("picture = \"fur.png\"\n\n[[sticker]]\npicture = \"horn.png\"\npart = \"cards\"\nx = -0.1\ny = -0.2\nsize = 40\nmirror = true\nbehind = true\n")
        let skin = try Skin(folder: place)
        let horn = try XCTUnwrap(skin.stickers.first)

        XCTAssertTrue(horn.mirror)
        XCTAssertEqual(horn.depth, .behind)
        XCTAssertEqual(horn.places, [SkinSticker.Place(x: -0.1, isFlipped: false), SkinSticker.Place(x: 1.1, isFlipped: true)])

        try skin.write()
        XCTAssertEqual(try Skin(folder: place).stickers, skin.stickers)
    }

    func testAStickerStaysWithinHalfItsSurfaceOutside() throws {
        let sticker = SkinSticker(picture: URL(fileURLWithPath: "/eyes.gif"), x: -3, y: 9)

        XCTAssertEqual(sticker.x, -0.5)
        XCTAssertEqual(sticker.y, 1.5)
        XCTAssertEqual(sticker.places, [SkinSticker.Place(x: -0.5, isFlipped: false)])
    }

    func testAStickerKeepsItsTurnItsOpacityAndWhetherItHides() throws {
        let place = try folder("picture = \"fur.png\"\n\n[[sticker]]\npicture = \"eyes.gif\"\nrotation = 400\nopacity = 0.4\nhidden = true\n")
        var skin = try Skin(folder: place)
        let eyes = try XCTUnwrap(skin.stickers.first)

        XCTAssertEqual(eyes.rotation, 40)
        XCTAssertEqual(eyes.opacity, 0.4)
        XCTAssertTrue(eyes.hidden)

        skin.stickers[0].rotation = -30
        try skin.write()
        XCTAssertEqual(try Skin(folder: place).stickers, skin.stickers)
    }

    func testTheStackRunsBottomFirstWithThePictureAsTheOnlyLayerThatIsNoSticker() throws {
        var skin = try Skin(folder: folder("picture = \"fur.png\""))
        skin.stickers = [
            SkinSticker(picture: URL(fileURLWithPath: "/horn.png"), part: .cards, depth: .behind), SkinSticker(picture: URL(fileURLWithPath: "/eyes.gif"), part: .cards),
            SkinSticker(picture: URL(fileURLWithPath: "/moon.png"), part: .panel), SkinSticker(picture: URL(fileURLWithPath: "/fish.gif"), part: .cards, depth: .inside)
        ]

        XCTAssertEqual(skin.stack(of: [.cards], hasSurface: true), [.sticker("horn.png"), .picture, .sticker("fish.gif"), .sticker("eyes.gif")])
        XCTAssertEqual(skin.stack(of: [.panel], hasSurface: false), [.sticker("moon.png")])
    }

    func testAStickerDraggedUnderThePictureLiesBehindAndOneBroughtOverItIsClipped() throws {
        var skin = try Skin(folder: folder("picture = \"fur.png\""))
        skin.stickers = [SkinSticker(picture: URL(fileURLWithPath: "/fish.gif"), part: .cards), SkinSticker(picture: URL(fileURLWithPath: "/bubbles.gif"), part: .cards)]
        let stack = { skin.stack(of: [.cards], hasSurface: true) }
        let depth = { (id: String) in skin.stickers.first { $0.id == id }?.depth }

        skin.move(.sticker("bubbles.gif"), to: 0, in: stack())
        XCTAssertEqual(stack(), [.sticker("bubbles.gif"), .picture, .sticker("fish.gif")])
        XCTAssertEqual(depth("bubbles.gif"), .behind)
        XCTAssertEqual(depth("fish.gif"), .front)

        skin.move(.sticker("bubbles.gif"), to: 2, in: stack())
        XCTAssertEqual(stack(), [.picture, .sticker("bubbles.gif"), .sticker("fish.gif")])
        XCTAssertEqual(depth("bubbles.gif"), .inside)

        skin.move(.picture, to: 2, in: stack())
        XCTAssertEqual(stack(), [.sticker("bubbles.gif"), .sticker("fish.gif"), .picture])
        XCTAssertEqual(depth("fish.gif"), .behind)
    }

    func testALookWhosePictureIsTakenOffStaysBareAndNeverBorrowsThePanelsPicture() throws {
        let panel = try Skin(folder: folder("picture = \"fur.png\"\nmaterial = \"liquid\"\n"))
        var spot = try Skin(folder: folder("picture = \"fur.png\"\nmaterial = \"hard\"\n"))

        spot.wear(nil, guess: nil)
        try spot.write()
        let read = try Skin(folder: spot.folder)

        XCTAssertNil(read.picture)
        XCTAssertEqual(read.lying(on: panel), read)
        var again = read
        again.wear(panel.picture, guess: nil)
        again.wear(nil, guess: nil)
        again.stickers = []
        XCTAssertNil(again.lying(on: panel).picture)
        XCTAssertEqual(Skin(stickersIn: spot.folder).lying(on: panel).picture, panel.picture)
    }

    func testASpotOfStickersLiesOnTheSurfaceOfThePanelAndKeepsItsOwnStickers() throws {
        let panel = try Skin(folder: folder("picture = \"fur.png\"\nmaterial = \"liquid\"\n\n[[sticker]]\npicture = \"moon.png\"\npart = \"panel\"\n"))
        var spot = Skin(stickersIn: URL(fileURLWithPath: "/Fish.skin"))
        spot.stickers = [SkinSticker(picture: URL(fileURLWithPath: "/Fish.skin/fish.gif"), part: .cards, depth: .inside)]

        let worn = spot.lying(on: panel)

        XCTAssertEqual(worn.picture, panel.picture)
        XCTAssertEqual(worn.material, .liquid)
        XCTAssertEqual(worn.folder, spot.folder)
        XCTAssertEqual(worn.stickers, spot.stickers)
        XCTAssertEqual(panel.lying(on: spot), panel)
        XCTAssertFalse(LookTarget(LookTarget.everyCardID).isCard)
        XCTAssertFalse(LookTarget(LookTarget.fieldID).isCard)
        XCTAssertTrue(LookTarget("openspot/timeline").isCard)
    }

    func testASkinOfStickersAloneHasNoPictureAndKeepsOpenspotsGlass() throws {
        let place = try folder("[[sticker]]\npicture = \"fish.gif\"\n", picture: nil)
        FileManager.default.createFile(atPath: place.appendingPathComponent("fish.gif").path, contents: Data())

        var skin = try Skin(folder: place)

        XCTAssertNil(skin.picture)
        XCTAssertNil(skin.atlas)
        XCTAssertEqual(skin.folder, place)
        XCTAssertEqual(skin.stickers.map(\.id), ["fish.gif"])
        skin.material = .soft
        try skin.write()
        XCTAssertEqual(try Skin(folder: place), skin)
        XCTAssertFalse(try String(contentsOf: place.appendingPathComponent(Skin.file), encoding: .utf8).contains("picture = \"\""))
    }

    func testAPictureAddedToStickersTakesItsGuessAndAChangedOneKeepsTheTuning() throws {
        var skin = Skin(stickersIn: URL(fileURLWithPath: "/Fish.skin"))
        let facts = SkinTexture.Facts(coherence: 0.5, spread: 0.5, tone: 0.05, detail: 0.5)
        let wet = SkinGuess(facts: facts, labels: ["water": 0.9]), woollen = SkinGuess(facts: facts, labels: ["wool": 0.9])
        XCTAssertNotEqual(wet.material, woollen.material)

        skin.wear(URL(fileURLWithPath: "/Fish.skin/water.png"), guess: wet)
        XCTAssertEqual(skin.material, wet.material)
        skin[.waviness] = 9
        skin.wear(URL(fileURLWithPath: "/Fish.skin/sea.png"), guess: woollen)

        XCTAssertEqual(skin.picture?.lastPathComponent, "sea.png")
        XCTAssertEqual(skin.material, wet.material)
        XCTAssertEqual(skin[.waviness], 9)
        skin.wear(nil, guess: nil)
        XCTAssertNil(skin.picture)
    }

    func testALowFlowMovesTheLiquidGentlyAndTheMostKeepsItsPace() throws {
        var skin = Skin(stickersIn: try temporaryFolder())
        skin.material = .liquid
        skin[.flow] = 0.16
        XCTAssertEqual(skin.flow, 0.0128, accuracy: 0.0001)
        skin[.flow] = 2
        XCTAssertEqual(skin.flow, 2)
    }

    func testRipplesAnswerThePointerGentlyEvenAtTheMost() throws {
        var skin = Skin(stickersIn: try temporaryFolder())
        skin.material = .liquid
        skin[.ripples] = 0.9
        XCTAssertEqual(skin.touchStrength, 0.318, accuracy: 0.001)
        skin[.ripples] = 1.8
        XCTAssertEqual(skin.touchStrength, 0.9, accuracy: 0.0001)
    }

    func testTheStockStickersAreThePicturesAndGifsOfTheirFolder() throws {
        let folder = try temporaryFolder()
        for name in ["b.png", "a.gif", "notes.txt"] { try Data().write(to: folder.appendingPathComponent(name)) }

        XCTAssertEqual(StockStickers.read(in: folder).map(\.lastPathComponent), ["a.gif", "b.png"])
        XCTAssertEqual(StockStickers.read(in: nil), [])
    }

    func testTheStockPicturesAreThePicturesOfTheirFolderInNaturalOrder() throws {
        let folder = try temporaryFolder()
        for name in ["Openspot 10.jpeg", "Openspot 2.jpeg", "notes.txt"] { try Data().write(to: folder.appendingPathComponent(name)) }

        XCTAssertEqual(StockPictures.read(in: folder).map(\.lastPathComponent), ["Openspot 2.jpeg", "Openspot 10.jpeg"])
        XCTAssertEqual(StockPictures.read(in: nil), [])
    }

    func testAWornCopyOfAStockPictureIsStockAndYourOwnIsNot() {
        let stock = [URL(fileURLWithPath: "/app/Pictures/Openspot 1.jpeg")]
        let folder = URL(fileURLWithPath: "/looks/a.skin")

        XCTAssertTrue(StockPictures.isStock(folder.appendingPathComponent("Openspot 1.jpeg"), among: stock))
        XCTAssertTrue(StockPictures.isStock(folder.appendingPathComponent("Openspot 1 2.jpeg"), among: stock))
        XCTAssertFalse(StockPictures.isStock(folder.appendingPathComponent("Openspot 12.jpeg"), among: stock))
        XCTAssertFalse(StockPictures.isStock(folder.appendingPathComponent("cat.png"), among: stock))
    }

    func testAStickerOfThePanelKeepsItsPart() throws {
        let place = try folder("picture = \"fur.png\"\n\n[[sticker]]\npicture = \"moon.png\"\npart = \"panel\"\nx = 0.8\ny = 0.1\n")
        let skin = try Skin(folder: place)

        XCTAssertEqual(skin.stickers.first?.part, .panel)
        XCTAssertEqual(skin.sticker(at: CGPoint(x: 160, y: 20), on: .panel, in: CGSize(width: 200, height: 200))?.sticker.id, "moon.png")
    }

    func testAStickerIsPutBackInItsPlaceOrTakenOff() throws {
        var skin = try Skin(folder: folder("picture = \"fur.png\""))
        skin.stickers = [SkinSticker(picture: URL(fileURLWithPath: "/horn.png")), SkinSticker(picture: URL(fileURLWithPath: "/eyes.gif"))]
        var horn = skin.stickers[0]
        horn.size = 120

        skin.put(horn)
        XCTAssertEqual(skin.stickers.map(\.size), [120, 64])

        skin.remove(sticker: "horn.png")
        XCTAssertEqual(skin.stickers.map(\.id), ["eyes.gif"])
    }

    func testAnOldStickerStandsStraightWhole() throws {
        let eyes = try XCTUnwrap(Skin(folder: folder("picture = \"fur.png\"\n\n[[sticker]]\npicture = \"eyes.gif\"\n")).stickers.first)

        XCTAssertEqual(eyes.rotation, 0)
        XCTAssertEqual(eyes.opacity, 1)
        XCTAssertFalse(eyes.hidden)
    }

    func testAPointFindsTheTopStickerItFallsOnAndItsMirror() throws {
        let room = CGSize(width: 100, height: 100)
        let horn = SkinSticker(picture: URL(fileURLWithPath: "/horn.png"), part: .cards, x: 0.2, y: 0.5, size: 20, mirror: true, depth: .behind)
        let eyes = SkinSticker(picture: URL(fileURLWithPath: "/eyes.gif"), part: .cards, x: 0.25, y: 0.5, size: 20)
        var hidden = SkinSticker(picture: URL(fileURLWithPath: "/star.png"), part: .cards, x: 0.25, y: 0.5, size: 20)
        hidden.hidden = true
        var skin = try Skin(folder: folder("picture = \"fur.png\""))
        skin.stickers = [horn, eyes, hidden]

        XCTAssertEqual(skin.sticker(at: CGPoint(x: 22, y: 50), on: .cards, in: room)?.sticker.id, "eyes.gif")
        XCTAssertEqual(skin.sticker(at: CGPoint(x: 12, y: 50), on: .cards, in: room)?.sticker.id, "horn.png")
        XCTAssertEqual(skin.sticker(at: CGPoint(x: 80, y: 50), on: .cards, in: room)?.place, SkinSticker.Place(x: 0.8, isFlipped: true))
        XCTAssertNil(skin.sticker(at: CGPoint(x: 22, y: 50), on: .field, in: room))
        XCTAssertNil(skin.sticker(at: CGPoint(x: 50, y: 10), on: .cards, in: room))
    }

    func testATurnedStickerHoldsOnlyWhatItsTurnedSquareCovers() {
        var star = SkinSticker(picture: URL(fileURLWithPath: "/star.png"), x: 0.5, y: 0.5, size: 40)
        let room = CGSize(width: 100, height: 100)

        XCTAssertTrue(star.holds(CGPoint(x: 69, y: 69), at: star.places[0], in: room))
        star.rotation = 45
        XCTAssertFalse(star.holds(CGPoint(x: 69, y: 69), at: star.places[0], in: room))
        XCTAssertTrue(star.holds(CGPoint(x: 77, y: 50), at: star.places[0], in: room))
    }

    func testADragOfTheMirrorMovesTheStickerTheOtherWay() {
        let horn = SkinSticker(picture: URL(fileURLWithPath: "/horn.png"), x: 0.2, y: 0.5, mirror: true)
        let room = CGSize(width: 200, height: 100)

        XCTAssertEqual(horn.moved(by: CGSize(width: 20, height: 10), from: horn.places[0], in: room).x, 0.3, accuracy: 0.0001)
        XCTAssertEqual(horn.moved(by: CGSize(width: 20, height: 10), from: horn.places[1], in: room).x, 0.1, accuracy: 0.0001)
        XCTAssertEqual(horn.moved(by: CGSize(width: 20, height: 10), from: horn.places[1], in: room).y, 0.6, accuracy: 0.0001)
    }

    func testADragKeepsTheStickerWithinItsReachOfTheRoom() {
        let star = SkinSticker(picture: URL(fileURLWithPath: "/star.png"), part: .panel, x: 0.9, y: 0.1)
        let room = CGSize(width: 400, height: 300)

        let far = star.moved(by: CGSize(width: 400, height: -300), from: star.places[0], in: room, reach: 90)
        let near = star.moved(by: CGSize(width: 20, height: -15), from: star.places[0], in: room, reach: 90)

        XCTAssertEqual(far.x, 1.225, accuracy: 0.0001)
        XCTAssertEqual(far.y, -0.3, accuracy: 0.0001)
        XCTAssertEqual(near.x, 0.95, accuracy: 0.0001)
        XCTAssertEqual(near.y, 0.05, accuracy: 0.0001)
    }

    func testTwoStickersOfOnePictureAreAFault() throws {
        XCTAssertEqual(try reason("picture = \"fur.png\"\n\n[[sticker]]\npicture = \"eyes.gif\"\n\n[[sticker]]\npicture = \"eyes.gif\"\n"), "skin.toml: two stickers name eyes.gif. Give each sticker a picture of its own.")
        XCTAssertEqual(try reason("picture = \"fur.png\"\n\n[[sticker]]\npicture = \"../eyes.gif\"\n"), "skin.toml: a sticker names a picture of its folder, such as picture = \"eyes.gif\".")
    }

    func testAPinchSizesAndTurnsTheStickerFromWhereItStarted() {
        let star = SkinSticker(picture: URL(fileURLWithPath: "/star.png"), size: 100, rotation: 170)
        let twisted = star.twisted(scale: 1.5, angle: 20)

        XCTAssertEqual(twisted.size, 150)
        XCTAssertEqual(twisted.rotation, -170)
    }

    func testAStickerOfAnUnknownPartIsAFault() throws {
        XCTAssertEqual(try reason("picture = \"fur.png\"\n\n[[sticker]]\npicture = \"eyes.gif\"\npart = \"sky\"\n"), "skin.toml: the part of a sticker is field, cards or panel.")
    }

    func testANumberOutsideItsRangeIsHeldToIt() throws {
        let skin = try Skin(folder: folder("picture = \"fur.png\"\nzoom = 90\ndim = -1\n"))

        XCTAssertEqual(skin[.zoom], Skin.Number.zoom.range.upperBound)
        XCTAssertEqual(skin[.dim], 0)
    }

    func testASkinSaysWhatIsWrongWithIt() throws {
        XCTAssertEqual(try reason("picture = \"../fur.png\""), "skin.toml: picture is the name of a file of its folder, such as \"fur.png\".")
        XCTAssertEqual(try reason("picture = \"fur.png\"", picture: nil), "The folder Fur.skin has no fur.png.")
        XCTAssertEqual(try reason("picture = \"fur.png\"\nmaterial = \"gas\""), "skin.toml: material is flat, soft, hard or liquid.")
        XCTAssertEqual(try reason("picture = \"fur.png\"\nlay = \"mosaic\""), "skin.toml: lay is pieces, cards or panel.")
        XCTAssertEqual(try reason("picture = \"fur.png\"\nshape = \"round\""), "skin.toml: shape is a number from 0 to 1.")
        XCTAssertEqual(try reason("picture = \"fur.png\"\nglow = 1"), "skin.toml: glow is not a key of a skin.")
    }

    func testAFolderWithNoSkinSaysSo() throws {
        XCTAssertThrowsError(try Skin(folder: temporaryFolder().appendingPathComponent("gone"))) { error in
            XCTAssertEqual((error as? SpotError)?.reason, "The folder gone has no skin.toml.")
        }
    }

    func testAStickerKeepsAPlaceForEachCardSizeAndCanHideOnOne() throws {
        let folder = try temporaryFolder().appendingPathComponent("Fur.look")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try folder.appendingPathComponent("horn.png").writePicture()
        var look = Skin(stickersIn: folder)
        let horn = SkinSticker(picture: folder.appendingPathComponent("horn.png"), part: .cards, x: 0.5, y: 0, size: 64)
        look.stickers = [horn]
        var moved = horn
        moved.x = 0.1
        moved.size = 30

        look.fit(moved, on: .small)
        look.put(look.stickers[0].showing(false, on: .large))
        try look.write()
        let read = try Skin(folder: folder)

        XCTAssertEqual(read.on(.small).stickers.first?.x, 0.1)
        XCTAssertEqual(read.on(.small).stickers.first?.size, 30)
        XCTAssertEqual(read.on(.wide).stickers.first?.x, 0.5)
        XCTAssertEqual(read.on(.large).stickers.first?.hidden, true)
        XCTAssertEqual(read.on(.wide).stickers.first?.hidden, false)
        XCTAssertTrue(FileManager.default.fileExists(atPath: folder.appendingPathComponent("look.toml").path))
    }
}
