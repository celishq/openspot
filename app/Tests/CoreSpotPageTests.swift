import XCTest
@testable import OpenspotCore

final class CoreSpotPageTests: XCTestCase {
    func testTheMakerOfACoreSpotIsOpenspotEvenWhenAnAccountSignedTheSameFiles() async throws {
        let root = try temporaryFolder()
        let places = AppPlaces.test(in: root)
        let spot = root.appendingPathComponent("core/timer.spot", isDirectory: true)
        try "#!/bin/sh\n".writeScript(to: spot.appendingPathComponent("timer.sh"), toml: "title = 'Timer'")
        try places.proofs.keep(try spot.signSpot(spot: "timer"))

        let read = await StorePlace.mine.readPage("timer", in: places, opened: nil, tools: SwiftBuild(tools: root), now: Date())

        let page = try XCTUnwrap(read)
        XCTAssertTrue(page.isCore)
        XCTAssertEqual(page.author, "Openspot")
        XCTAssertEqual(page.origin, "Comes with the app")
        XCTAssertFalse(page.history.isSigned)
    }

    func testAnUnsignedSpotOfYoursStillSaysUnsigned() async throws {
        let root = try temporaryFolder()
        let places = AppPlaces.test(in: root)
        try "#!/bin/sh\n".writeScript(to: root.appendingPathComponent("spots/cups.spot/cups.sh"), toml: "title = 'Cups'")

        let page = await StorePlace.mine.readPage("cups", in: places, opened: nil, tools: SwiftBuild(tools: root), now: Date())

        XCTAssertEqual(page?.isCore, false)
        XCTAssertEqual(page?.author, "Unsigned")
        XCTAssertEqual(page?.origin, "")
    }
}
