import XCTest
@testable import OpenspotCore

final class SkinCardLooksTests: XCTestCase {
    private func look(_ name: String, in looks: URL, material: String = "liquid") throws {
        let folder = looks.appendingPathComponent("\(name).look")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try "material = \"\(material)\"\nlay = \"cards\"\n".write(to: folder.appendingPathComponent("look.toml"), atomically: true, encoding: .utf8)
    }

    func testTheSpotsOfASkinWearItsLooksAndOneThatIsGoneIsLeftOut() throws {
        let place = try temporaryFolder()
        let looks = place.appendingPathComponent("looks")
        try look("Water", in: looks)
        try look("Fur", in: looks, material: "soft")
        var skin = Skin(stickersIn: place.appendingPathComponent("Mine.skin"))
        skin.cardLook = "Fur"
        skin.cardLooks = ["weather": .worn("Water"), "notes": .plain, "timer": .worn("Gone")]

        let spots = Skin.readCardLooks(of: skin, in: looks)

        XCTAssertEqual(spots[LookTarget.everyCardID]??.material, .soft)
        XCTAssertEqual(spots["weather"]??.material, .liquid)
        XCTAssertEqual(spots["notes"], .some(nil))
        XCTAssertEqual(spots["timer"], .some(nil))
        XCTAssertEqual(Skin.readCardLooks(of: nil, in: looks), [:])
    }

    func testTheLooksOfASkinAreKeptInItsFile() throws {
        let folder = try temporaryFolder().appendingPathComponent("Mine.skin")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var skin = Skin(stickersIn: folder)
        skin.cardLook = "Fur"
        skin.cardLooks = ["openspot/settings": .worn("Water"), LookTarget.fieldID: .plain]

        try skin.write()
        let text = try String(contentsOf: folder.appendingPathComponent("skin.toml"), encoding: .utf8)

        XCTAssertTrue(text.contains("look = \"Fur\""), text)
        XCTAssertTrue(text.contains("[looks]"), text)
        XCTAssertEqual(try Skin(folder: folder).cardLooks, skin.cardLooks)
        XCTAssertEqual(try Skin(folder: folder).cardLook, "Fur")
    }

    func testALookThatNamesAPathIsAFault() throws {
        let folder = try temporaryFolder().appendingPathComponent("Mine.skin")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try "[looks]\nweather = \"../Water\"\n".write(to: folder.appendingPathComponent("skin.toml"), atomically: true, encoding: .utf8)

        XCTAssertThrowsError(try Skin(folder: folder)) { error in
            XCTAssertEqual((error as? SpotError)?.reason, "skin.toml: the look of weather is the name of a look, or false for none.")
        }
    }

    func testALookIsReadFromItsOwnFile() throws {
        let looks = try temporaryFolder()
        try look("Water", in: looks)

        let water = try XCTUnwrap(Skin.look(named: "Water", in: looks))

        XCTAssertTrue(water.isLook)
        XCTAssertEqual(water.name, "Water")
        XCTAssertNil(Skin.look(named: "../Water", in: looks))
    }

    func testTheConfigPathIsTheWornSkinAndAMissingOneIsNone() throws {
        let place = try temporaryFolder().appendingPathComponent("Mine.skin")
        try FileManager.default.createDirectory(at: place, withIntermediateDirectories: true)
        try Skin(stickersIn: place).write()

        XCTAssertEqual(Skin.worn(place.path)?.folder.standardizedFileURL, place.standardizedFileURL)
        XCTAssertNil(Skin.worn(place.appendingPathComponent("gone.skin").path))
        XCTAssertNil(Skin.worn(nil))
    }

    func testOnlyTheWornSkinReadsAConfigPath() throws {
        let app = Repo.root.appendingPathComponent("app")
        let files = ["Core", "Shell"].flatMap { FileManager.default.enumerator(at: app.appendingPathComponent($0), includingPropertiesForKeys: nil)?.compactMap { $0 as? URL } ?? [] }
        let found = try files.filter { $0.pathExtension == "swift" && $0.lastPathComponent != "Skin+Worn.swift" }.filter { file in
            try String(contentsOf: file, encoding: .utf8).contains("Skin(folder: URL(fileURLWithPath:")
        }.map(\.lastPathComponent)
        XCTAssertEqual(found, [])
    }

    func testASizeOfASpotWearsItsOwnLookThenTheSpotsThenTheLookOfAllSpots() {
        var skin = Skin(stickersIn: URL(fileURLWithPath: "/none.skin"))
        skin.cardLook = "All"
        skin.cardLooks = ["weather": .worn("Weather"), "weather@square": .worn("Square"), "notes@sheet": .plain]

        XCTAssertEqual(skin.cardLook(of: "weather@square"), .worn("Square"))
        XCTAssertEqual(skin.cardLook(of: "weather@wide"), .worn("Weather"))
        XCTAssertEqual(skin.cardLook(of: "weather"), .worn("Weather"))
        XCTAssertEqual(skin.cardLook(of: "notes@sheet"), .plain)
        XCTAssertEqual(skin.cardLook(of: "notes@square"), .worn("All"))
    }

    func testTheTargetOfOneSizeOrTheWindowNamesItsSpotAndItsFrame() {
        let square = LookTarget.card("openspot/themes", on: .card(.square))
        let window = LookTarget.card("openspot/themes", on: .sheet)

        XCTAssertEqual(square.id, "openspot/themes@square")
        XCTAssertEqual(window.id, "openspot/themes@sheet")
        XCTAssertEqual(square.spot, "openspot/themes")
        XCTAssertEqual(LookTarget(square.id), square)
        XCTAssertEqual(LookTarget.card("openspot/themes").spot, "openspot/themes")
        XCTAssertEqual(LookTarget.panel.spot, nil)
        XCTAssertEqual(LookTarget.everyCard.spot, nil)
    }
}
