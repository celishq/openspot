import XCTest
@testable import OpenspotCore

final class UpdateSpotTests: BuiltInCase {
    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
    }

    func testAReadStartsOneOpenspotAndNoJq() async throws {
        let programs = try countPrograms()

        _ = try await spot("updates").state(timeout: 60)

        XCTAssertEqual(programs(), ["openspot app status"])
    }

    func testTheCardShowsTheVersionAndAPressChecks() async throws {
        let spot = try spot("updates")

        let state = try await spot.state(timeout: 60)
        _ = try await spot.perform("update", timeout: 60)

        XCTAssertEqual(state, SpotState(title: "Updates", subtitle: version, isOnPanel: false))
        let checks = await app.checks
        let installs = await app.installs
        XCTAssertEqual(checks, 1)
        XCTAssertEqual(installs, 0)
    }

    func testAReadyUpdateShowsAndAPressRestarts() async throws {
        await app.set(update: "0.3.0", calls: 0)
        let spot = try spot("updates")

        let state = try await spot.state(timeout: 60)
        _ = try await spot.perform("update", timeout: 60)

        XCTAssertEqual(state, SpotState(title: "Restart", subtitle: "Update 0.3.0", isOnPanel: true))
        let checks = await app.checks
        let installs = await app.installs
        XCTAssertEqual(checks, 0)
        XCTAssertEqual(installs, 1)
    }

    func testItReadsAtLaunchAndWhenTheAppHasAnUpdateAndNotAtEachPanelOpen() throws {
        let spot = try spot("updates")

        XCTAssertTrue(spot.triggers.events.contains(EventName.appUpdate))
        XCTAssertTrue(spot.triggers.events.contains(EventName.appLaunch))
        XCTAssertFalse(spot.triggers.showsOnPanel)
        XCTAssertTrue(spot.showsState)
        XCTAssertTrue(spot.isBuiltIn)
    }

    func testUpdateNamesItsWaitAndRestartsEvenWithRunningWork() async throws {
        await app.set(update: "0.3.0", calls: 2)
        let spot = try spot("updates")
        let effects = try recordEffects()

        XCTAssertEqual(spot.commands.first { $0.id == "update" }?.confirm, "Updating Openspot.")
        _ = try await spot.perform("update", timeout: 60)

        XCTAssertEqual(effects(), [])
        let installs = await app.installs
        XCTAssertEqual(installs, 1)
    }
}
