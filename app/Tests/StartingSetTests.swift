import XCTest
@testable import OpenspotCore

final class StartingSetTests: XCTestCase {
    func testANewMacStartsWithEachStartingSpotOfTheCoreAndOfTheStore() throws {
        let root = try temporaryFolder()
        for (folder, id) in [("core", "apps"), ("core", "mine"), ("store", "system"), ("store", "rss")] {
            try "#!/bin/sh\n".writeScript(to: root.appendingPathComponent(folder).spotFile(id))
        }
        let places = AppPlaces.test(["OPENSPOT_SPOTS": root.appendingPathComponent("spots").path, "OPENSPOT_CORE": root.appendingPathComponent("core").path, "OPENSPOT_STORE": root.appendingPathComponent("store").path])

        let starting = places.readStartingSet()

        XCTAssertEqual(starting, StartingSet(core: ["apps"], store: ["system"]))
        XCTAssertEqual(starting.all, ["apps", "system"])
    }
}
