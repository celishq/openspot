import XCTest
@testable import OpenspotCore

final class ThemeSurfacesTests: XCTestCase {
    private var folder: URL!

    override func setUpWithError() throws {
        folder = try temporaryFolder().appendingPathComponent("Mine.theme")
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("pictures"), withIntermediateDirectories: true)
        for name in ["fur.png", "sea.png", "horn.png"] { try folder.appendingPathComponent("pictures/\(name)").writePicture() }
    }

    private let panel = "[surface]\npicture = \"fur.png\"\nmaterial = \"liquid\"\nlay = \"pieces\"\nwaviness = 7\n"

    private func write(_ name: String, _ text: String) throws {
        let file = folder.appendingPathComponent(name)
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try text.write(to: file, atomically: true, encoding: .utf8)
    }

    private func text(_ name: String) throws -> String {
        try String(contentsOf: folder.appendingPathComponent(name), encoding: .utf8)
    }

    private func change(_ target: LookTarget, _ work: (inout Skin) -> Void) throws {
        var surfaces = ThemeSurfaces(reading: folder)
        var skin = surfaces.skin(of: target)
        work(&skin)
        surfaces.set(skin, of: target)
        try surfaces.write(target)
        XCTAssertEqual(ThemeSurfaces(reading: folder).skin(of: target), surfaces.skin(of: target))
    }

    private func read(_ spot: String) -> Skin {
        ThemeSurfaces(reading: folder).skin(of: LookTarget(spot))
    }

    func testAThemeWithNoSurfaceHasNoneAndASpotThenShowsThePlainCard() throws {
        try write("theme.toml", "[dark]\nink = \"#FF0000\"\n")

        let surfaces = ThemeSurfaces(reading: folder)

        XCTAssertNil(surfaces.panel)
        XCTAssertEqual(surfaces.cards, [:])
        XCTAssertNil(surfaces.skin(of: .card("weather")).picture)
    }

    func testASizeTakesFromItsSpotTheSpotFromThePanel() throws {
        try write("theme.toml", panel)
        try write("spots/weather.toml", "[dark]\ntext = \"#FF0000\"\n\n[surface]\nwaviness = 3\n")
        try write("spots/weather@strip.toml", "[dark]\nselection = \"#00FF00\"\n\n[surface]\nmaterial = \"hard\"\n")

        let spot = read("weather"), strip = read("weather@strip"), square = read("notes")

        XCTAssertEqual([spot.material, strip.material, square.material], [.liquid, .hard, .liquid])
        XCTAssertEqual([spot[.waviness], strip[.waviness], square[.waviness]], [3, 3, 7])
        XCTAssertEqual(strip.picture?.lastPathComponent, "fur.png")
        XCTAssertEqual(strip.colours.colour(.text, isDark: true)?.text, "#FF0000")
        XCTAssertEqual(strip.colours.colour(.selection, isDark: true)?.text, "#00FF00")
        XCTAssertNil(spot.colours.colour(.selection, isDark: true))
        XCTAssertEqual(ThemeSurfaces(reading: folder).own, ["weather", "weather@strip"])
    }

    func testALevelKeepsOnlyWhatDiffersSoALaterChangeAboveReachesIt() throws {
        try write("theme.toml", panel)

        try change(.card("weather")) { $0.colours.set(.text, isDark: false, to: ThemeColor(text: "#112233")) }
        XCTAssertEqual(try text("spots/weather.toml"), "[light]\ntext = \"#112233\"\n")

        try change(.panel) { $0.material = .hard }
        XCTAssertEqual(read("weather").material, .hard)
    }

    func testALevelWithItsOwnPictureTakesNothingOfTheSurfaceAbove() throws {
        try write("theme.toml", panel)
        let sea = folder.appendingPathComponent("pictures/sea.png")

        try change(.card("weather")) {
            $0.wear(sea, guess: nil)
            $0.material = .soft
        }
        try change(.panel) { $0[.dim] = 0.2 }

        XCTAssertEqual(read("weather").picture, sea)
        XCTAssertEqual(read("weather")[.dim], Skin.Number.dim.standard)
    }

    func testAPictureTakenOffASpotStaysOff() throws {
        try write("theme.toml", panel)

        try change(.card("weather")) { $0.wear(nil, guess: nil) }

        XCTAssertNil(read("weather").picture)
        XCTAssertTrue(read("weather").isBare)
        XCTAssertNil(read("weather@strip").picture)
        XCTAssertNil(read("weather").lying(on: read("notes")).picture)
    }

    func testANumberSetBackToTheStandardStaysSoUnderAPanelThatChangesIt() throws {
        try write("theme.toml", panel)

        try change(.card("weather")) { $0[.waviness] = Skin.Number.waviness.standard }

        XCTAssertEqual(read("weather")[.waviness], Skin.Number.waviness.standard)
    }

    func testTheStickersOfCardsComeFromThePanelUntilTheSpotHasItsOwnOrNone() throws {
        try write("theme.toml", panel + "\n[[sticker]]\npicture = \"horn.png\"\npart = \"cards\"\n\n[[sticker]]\npicture = \"sea.png\"\npart = \"panel\"\n")
        XCTAssertEqual(read("weather").stickers.map(\.id), ["horn.png"])

        try change(.card("weather")) { $0.stickers = [] }

        XCTAssertEqual(read("weather").stickers, [])
        XCTAssertEqual(try text("spots/weather.toml"), "stickers = false\n")
        XCTAssertEqual(read("notes").stickers.map(\.id), ["horn.png"])
    }

    func testAnEmptyLevelIsStillTheSpotsOwn() throws {
        try write("theme.toml", panel)

        try change(.card("openspot/store")) { _ in }

        XCTAssertEqual(ThemeSurfaces(reading: folder).own, ["openspot/store"])
        XCTAssertTrue(FileManager.default.fileExists(atPath: folder.appendingPathComponent("spots/openspot/store.toml").path))
    }

    func testTheSurfaceOfThePanelLeavesTheRestOfTheThemeAsItIs() throws {
        try write("theme.toml", "# Mine\n\n[dark]\nink = \"#FF0000\"\n\n[look]\ncorner = 27\n")

        try change(.panel) { $0.material = .soft }
        XCTAssertEqual(try text("theme.toml"), "# Mine\n\n[dark]\nink = \"#FF0000\"\n\n[look]\ncorner = 27\n\n[surface]\nmaterial = \"soft\"\n")

        try change(.panel) { $0.material = .flat }
        XCTAssertEqual(try text("theme.toml"), "# Mine\n\n[dark]\nink = \"#FF0000\"\n\n[look]\ncorner = 27\n")
    }

    func testAWrongLevelIsAFaultThatNamesItsFileAndTheOthersStay() throws {
        try write("theme.toml", panel)
        try write("spots/notes.toml", "[light]\nborder = \"#202020\"\n")
        try write("spots/timer.toml", "glow = 1\n")
        try write("spots/weather.toml", "[surface]\nmaterial = \"soft\"\n")

        let surfaces = ThemeSurfaces(reading: folder)

        XCTAssertEqual(surfaces.faults, [
            "spots/notes.toml: border is not a colour of a spot in a theme. A spot has text, selection and background.",
            "spots/timer.toml: glow is not a key of a spot in a theme."
        ])
        XCTAssertEqual(surfaces.own, ["weather"])
    }

    func testASpotNeverWritesOutsideItsTheme() throws {
        var surfaces = ThemeSurfaces(reading: folder)
        surfaces.set(surfaces.skin(of: .card("../weather")), of: .card("../weather"))

        XCTAssertThrowsError(try surfaces.write(.card("../weather")))
        XCTAssertFalse(FileManager.default.fileExists(atPath: folder.appendingPathComponent("weather.toml").path))
    }

    func testASweepDropsOnlyThePicturesNoLevelUsesAndNeverALostOne() throws {
        try write("theme.toml", panel)
        try write("spots/weather.toml", "[[sticker]]\npicture = \"horn.png\"\npart = \"cards\"\n")
        try folder.appendingPathComponent("pictures/only.png").writePicture()

        ThemeSurfaces(reading: folder).sweep { $0.lastPathComponent == "only.png" }

        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: folder.appendingPathComponent("pictures").path).sorted(), ["fur.png", "horn.png", "only.png"])
    }

    func testAStickerKeepsAPlaceForEachCardSizeAndCanHideOnOne() throws {
        try write("theme.toml", panel)
        let horn = SkinSticker(picture: folder.appendingPathComponent("pictures/horn.png"), part: .cards, x: 0.5, y: 0, size: 64)
        var moved = horn
        moved.x = 0.1
        moved.size = 30

        try change(.card("weather")) { look in
            look.stickers = [horn]
            look.fit(moved, on: .small)
            look.put(look.stickers[0].showing(false, on: .large))
        }

        let look = read("weather")
        XCTAssertEqual(look.on(.small).stickers.first?.x, 0.1)
        XCTAssertEqual(look.on(.small).stickers.first?.size, 30)
        XCTAssertEqual(look.on(.wide).stickers.first?.x, 0.5)
        XCTAssertEqual(look.on(.large).stickers.first?.hidden, true)
    }

    func testTheTargetOfOneSizeOrTheWindowNamesItsSpotAndItsFrame() {
        let square = LookTarget.card("openspot/themes", on: .card(.square))

        XCTAssertEqual(square.id, "openspot/themes@square")
        XCTAssertEqual(LookTarget.card("openspot/themes", on: .sheet).id, "openspot/themes@sheet")
        XCTAssertEqual(square.spot, "openspot/themes")
        XCTAssertEqual(LookTarget(square.id), square)
        XCTAssertNil(LookTarget.panel.spot)
        XCTAssertFalse(LookTarget(LookTarget.fieldID).isCard)
    }
}
