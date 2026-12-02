import XCTest
@testable import OpenspotCore

final class StartingSetTests: XCTestCase {
    func testANewMacStartsWithEachStartingSpotOfTheCoreAndOfTheStore() throws {
        let root = try temporaryFolder()
        for (folder, id) in [("core", "apps"), ("core", "mine"), ("store", "caffeinate"), ("store", "rss")] {
            try "#!/bin/sh\n".writeScript(to: root.appendingPathComponent(folder).spotFile(id))
        }
        let places = AppPlaces(
            environment: [
                "OPENSPOT_CONFIG": root.appendingPathComponent("config").path, "OPENSPOT_SPOTS": root.appendingPathComponent("spots").path,
                "OPENSPOT_CORE": root.appendingPathComponent("core").path, "OPENSPOT_STORE": root.appendingPathComponent("store").path
            ],
            home: root,
            defaults: UserDefaults(suiteName: "openspot-starting-\(UUID().uuidString)") ?? .standard,
            defaultConfig: nil
        )

        let starting = places.readStartingSet()

        XCTAssertEqual(starting, StartingSet(core: ["apps"], store: ["caffeinate"]))
        XCTAssertEqual(starting.all, ["apps", "caffeinate"])
    }
}
