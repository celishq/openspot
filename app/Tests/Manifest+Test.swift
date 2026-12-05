import XCTest
@testable import OpenspotCore

extension Manifest {
    static func test(_ toml: String, main: String) throws -> Manifest {
        try Manifest(text: toml.naming(main: main), folder: "/spots").script(main)
    }
}

extension XCTestCase {
    @nonobjc func loaded(toml: String) throws -> (spot: Spot?, refused: [String]) {
        let spots = try temporaryFolder()
        try "#!/bin/sh\necho\n".writeScript(to: spots.appendingPathComponent("snooze.spot/snooze.sh"), toml: toml)
        let scan = try SpotsFolder(url: spots).scan()
        return (scan.spots.first, scan.refused.map(\.reason))
    }
}
