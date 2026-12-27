import XCTest
@testable import OpenspotCore

@MainActor
final class WindowEventsTests: SpotRunsCase {
    private static let uses = "uses = { windows = 'Reads your windows.' }\n"
    private let mac = FakeMac()

    private var told: String {
        "\(TestSpot.event)\necho \"$ev ${val:-none}\" >> '\(path("told"))'"
    }

    private func listening(_ on: String, _ body: String = "") throws {
        try script(toml: Self.uses + "[on]\n" + on, "\(told)\n\(body)")
        _ = try scanned()
        runs.listen(to: mac)
    }

    func testEachWindowThatClosesRunsTheSpotWhileItsEarlierRunsGoOn() async throws {
        try listening("\"openspot.window.close\" = true", untilRelease)

        for app in ["a.one", "a.two", "a.three"] { mac.heard?(.named(EventName.windowClose, value: app)) }

        try await wait("a run for each close") { Set(self.log("told")) == ["openspot.window.close a.one", "openspot.window.close a.two", "openspot.window.close a.three"] }
        XCTAssertEqual(log("told").count, 3)
        openGate()
        try await allEnded()
    }

    func testAPatternPicksTheAppsWhoseWindowsRunTheSpot() async throws {
        try listening("\"openspot.window.open\" = \"^com[.]apple[.]\"")

        mac.heard?(.named(EventName.windowOpen, value: "org.other"))
        mac.heard?(.named(EventName.windowClose, value: "com.apple.Safari"))
        mac.heard?(.named(EventName.windowOpen, value: "com.apple.Safari"))

        try await wait("the run of the open") { !self.log("told").isEmpty }
        try await allEnded()
        XCTAssertEqual(log("told"), ["openspot.window.open com.apple.Safari"])
    }

    func testTheWindowEventsStartNoWatchOfTheSleep() throws {
        try listening("\"openspot.window.close\" = true")

        XCTAssertEqual(mac.watches.last?.watches(EventName.windowClose), true)
        XCTAssertFalse(runs.sleep.isWatched)
    }

    func testAPermissionThatChangesStartsTheWatchOfTheMacAgain() throws {
        try listening("\"openspot.window.close\" = true")
        let count = mac.watches.count

        runs.raise(.named(EventName.accessChange, value: "accessibility"))

        XCTAssertEqual(mac.watches.count, count + 1)
        XCTAssertEqual(mac.watches.last?.watches(EventName.windowClose), true)
    }

    func testASpotThatListsAWindowEventWithoutWindowsIsRefused() throws {
        try script(toml: "[on]\n\"openspot.window.open\" = true")

        let refused = try KeptScan.shared.load(SpotsFolder(url: folder)).result(hosted: []).refused

        XCTAssertTrue(refused.first?.reason.contains("needs windows in uses") == true, refused.first?.reason ?? "")
    }
}
