import XCTest
@testable import OpenspotCore

final class SpotIDTests: XCTestCase {
    private var folder: URL!

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("openspot-id-\(UUID().uuidString)")
        try "#!/bin/sh\n".writeScript(to: folder.appendingPathComponent("weather.spot/weather.sh"))
        try "#!/bin/sh\n".writeScript(to: folder.appendingPathComponent("home.spot/home.sh"), toml: "title = 'Home'")
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: folder)
    }

    func testEachIDThatAScanGivesFindsItsFileAgain() throws {
        let spots = try SpotsFolder(url: folder).scan().spots

        XCTAssertEqual(spots.map(\.id).sorted(), ["home", "weather"])
        for spot in spots {
            let id = SpotID(spot.id)
            XCTAssertEqual(id, SpotID(file: spot.url, manifest: Manifest(beside: spot.url)))
            XCTAssertEqual(id.file(in: folder)?.lastPathComponent, spot.url.lastPathComponent)
            XCTAssertEqual(id.description, spot.id)
        }
    }

    func testAnIDNamesItsSpotFolderAndThePlaceOfItsScript() {
        let lights = SpotID("home/lights")

        XCTAssertEqual(lights.folderName, "home.spot")
        XCTAssertEqual(lights.file(in: folder, extension: "js").path, folder.appendingPathComponent("home.spot/lights.js").path)
        XCTAssertEqual(SpotID("weather").file(in: folder, extension: "sh").path, folder.appendingPathComponent("weather.spot/weather.sh").path)
        XCTAssertNil(SpotID("home/gone").file(in: folder))
    }

    func testMainOfSpotTomlNamesTheScriptOfAFolderOfAnyName() throws {
        let other = folder.appendingPathComponent("other.spot")
        try "#!/bin/sh\necho hi\n".writeScript(to: other.appendingPathComponent("zoom.sh"))
        try "#!/bin/sh\n".writeScript(to: other.appendingPathComponent("other.sh"))
        try "main = 'zoom.sh'\ntitle = 'Zoom'\n".write(to: other.appendingPathComponent(Manifest.fileName), atomically: true, encoding: .utf8)

        let spots = try SpotsFolder(url: folder).scan().spots.filter { $0.id.hasPrefix("other") }

        XCTAssertEqual(spots.map(\.id), ["other"])
        XCTAssertEqual(spots.map(\.name), ["Zoom"])
        XCTAssertEqual(spots.first?.url.lastPathComponent, "zoom.sh")
        XCTAssertEqual(SpotID("other").file(in: folder)?.lastPathComponent, "zoom.sh")
        XCTAssertEqual(SpotID(file: other.appendingPathComponent("zoom.sh"), manifest: Manifest(folder: other)), SpotID("other"))
    }

    func testAScriptsTableNamesItsFileWithMainAndItsIDByTheTable() throws {
        let home = folder.appendingPathComponent("home.spot")
        try "#!/bin/sh\n".writeScript(to: home.appendingPathComponent("light-control.sh"))
        try "#!/bin/sh\n".writeScript(to: home.appendingPathComponent("lights.sh"))
        try "title = 'Home'\n\n[scripts.lights]\nmain = 'light-control.sh'\ntitle = 'Lights'\n".write(to: home.appendingPathComponent(Manifest.fileName), atomically: true, encoding: .utf8)
        let manifest = Manifest(folder: home)

        XCTAssertEqual(try manifest.script("light-control.sh").title, "Lights")
        XCTAssertFalse(manifest.describes("lights.sh"))
        XCTAssertEqual(SpotID(file: home.appendingPathComponent("light-control.sh"), manifest: manifest), SpotID("home/lights"))
        XCTAssertEqual(SpotID("home/lights").file(in: folder)?.lastPathComponent, "light-control.sh")
    }

    func testScriptsOfOneSpotFolderAreOneUnit() {
        XCTAssertTrue(SpotID("home/lights").isSameFolder(as: SpotID("home")))
        XCTAssertTrue(SpotID(path: "home.spot/lights.sh").isSameFolder(as: SpotID("home/fan")))
        XCTAssertFalse(SpotID("home").isSameFolder(as: SpotID("homes")))
    }
}
