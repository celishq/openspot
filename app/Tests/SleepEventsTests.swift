import XCTest
@testable import OpenspotCore

@MainActor
final class SleepEventsTests: SpotRunsCase {
    private final class FakeMac: MacEvents, @unchecked Sendable {
        var heard: (@MainActor (AppSignal) -> Void)?
        var idleSeconds: TimeInterval = 0
        var lit: [MacDisplay] = []
        private(set) var allowed = 0
        private(set) var watches: [MacWatch] = []

        func listen(_ heard: @escaping @MainActor (AppSignal) -> Void) {
            self.heard = heard
        }

        func watch(_ watch: MacWatch) {
            watches.append(watch)
        }

        func readDisplays() -> [MacDisplay] {
            lit
        }

        func allowSleep() {
            allowed += 1
        }

        var clipboardCount: Int {
            0
        }

        func measureLoad() -> LoadSample {
            LoadSample(busy: 0, total: 0, memory: 0)
        }
    }

    private let mac = FakeMac()
    private let studio = MacDisplay(id: 3, name: "Studio Display")
    private let builtIn = MacDisplay(id: 1, name: "Built-in Retina Display")

    private var told: String {
        "\(TestSpot.event)\necho \"$ev ${val:-none}\" >> '\(path("told"))'"
    }

    private func listening(_ toml: String, _ body: String = "") throws {
        try script(toml: toml, "\(told)\n\(body)")
        _ = try scanned()
        runs.listen(to: mac)
    }

    func testASpotThatListsTheSleepRunsBeforeTheMacSleepsAndTheSleepWaitsForItsEnd() async throws {
        try listening("uses = { power = 'Holds the sleep.' }\n[on]\n\"openspot.mac.sleep\" = true", untilRelease)

        mac.heard?(.sleeping)

        try await wait("the run of the sleep") { self.log("told") == ["openspot.mac.sleep none"] }
        XCTAssertEqual(mac.allowed, 0)
        XCTAssertFalse(runs.isPanelOpen)
        openGate()
        try await wait("the sleep to go on") { self.mac.allowed == 1 }
    }

    func testTheSleepGoesOnAfterSixSecondsWhenTheRunHasNotEnded() async throws {
        try listening("uses = { power = 'Holds the sleep.' }\n[on]\n\"openspot.mac.sleep\" = true", untilRelease)
        mac.heard?(.sleeping)
        try await wait("the run of the sleep") { self.log("told") == ["openspot.mac.sleep none"] }

        time += 5.9
        XCTAssertEqual(mac.allowed, 0)
        time += 0.2

        try await wait("the sleep to go on") { self.mac.allowed == 1 }
        openGate()
        try await allEnded()
        XCTAssertEqual(mac.allowed, 1)
    }

    func testASleepThatNoSpotHoldsGoesOnAtOnce() throws {
        try listening("[on]\n\"openspot.display.wake\" = true")

        mac.heard?(.sleeping)

        XCTAssertEqual(mac.allowed, 1)
    }

    func testASleepAfterABackgroundWakeRunsNothingAndGoesOnAtOnce() async throws {
        try listening("uses = { power = 'Holds the sleep.' }\n[on]\n\"openspot.mac.sleep\" = true")
        mac.heard?(.sleeping)
        try await wait("the first sleep to go on") { self.mac.allowed == 1 }

        mac.heard?(.sleeping)

        XCTAssertEqual(mac.allowed, 2)
        try await allEnded()
        XCTAssertEqual(log("told"), ["openspot.mac.sleep none"])
    }

    private func listeningUnreviewed(_ toml: String) throws -> () -> [String] {
        try script(toml: toml, told)
        let scan = try scanned()
        runs.take(scan, unreviewed: ["script"])
        nonisolated(unsafe) var asked: [String] = []
        runs.onScheduleAsk = { asked.append($0) }
        runs.listen(to: mac)
        return { asked }
    }

    func testTheAskToAllowARunAtSleepWaitsUntilTheMacIsAwakeAgain() async throws {
        let asked = try listeningUnreviewed("uses = { power = 'Holds the sleep.' }\n[on]\n\"openspot.mac.sleep\" = true")

        mac.heard?(.sleeping)

        XCTAssertEqual(mac.allowed, 1)
        XCTAssertEqual(asked(), [])
        mac.heard?(.wake)
        XCTAssertEqual(asked(), ["script"])
        try await allEnded()
        XCTAssertEqual(log("told"), [])
    }

    func testTheAskComesAgainAfterEachHeldRunUntilThePersonAllowsIt() async throws {
        let asked = try listeningUnreviewed("uses = { power = 'Holds the sleep.' }\n[on]\n\"openspot.mac.sleep\" = true")
        mac.heard?(.sleeping)
        mac.heard?(.wake)

        mac.heard?(.sleeping)
        mac.heard?(.wake)
        XCTAssertEqual(asked(), ["script", "script"])
        mac.heard?(.wake)
        XCTAssertEqual(asked(), ["script", "script"])

        runs.allowSchedule(of: "script")
        mac.heard?(.sleeping)
        try await wait("the run of the sleep") { self.log("told") == ["openspot.mac.sleep none"] }
        mac.heard?(.wake)
        XCTAssertEqual(asked(), ["script", "script"])
    }

    func testTheAskToAllowARunAtADarkDisplayWaitsUntilADisplayLights() async throws {
        mac.lit = [builtIn, studio]
        let asked = try listeningUnreviewed("[on]\n\"openspot.display.sleep\" = true")

        mac.lit = []
        mac.heard?(.displays)
        try await wait("the look at the dark displays") { self.runs.heldAsks == ["script"] }
        XCTAssertEqual(asked(), [])
        mac.lit = [builtIn]
        mac.heard?(.displays)

        try await wait("the ask") { asked() == ["script"] }
        XCTAssertEqual(log("told"), [])
    }

    func testTheAskToAllowARunAtAWakeComesAtOnce() throws {
        let asked = try listeningUnreviewed("[on]\n\"openspot.mac.wake\" = true")

        mac.heard?(.wake)

        XCTAssertEqual(asked(), ["script"])
    }

    func testAShownSpotDrawsAgainAfterItsRunAtAnEventAndAHiddenOneDoesNot() async throws {
        try listening("[on]\n\"openspot.mac.wake\" = true")
        mac.heard?(.wake)
        try await wait("the run of the wake") { self.log("told") == ["openspot.mac.wake none"] }
        try await allEnded()
        XCTAssertEqual(log("told"), ["openspot.mac.wake none"])

        runs.take(panel: ["script"])
        runs.isPanelOpen = true
        try await allEnded()
        let shown = log("told").count
        mac.heard?(.wake)

        try await wait("the frame drawn after the run") {
            let later = self.log("told").dropFirst(shown)
            return later.firstIndex(of: "openspot.mac.wake none").map { later[$0...].contains("openspot.spot.change none") } ?? false
        }
    }

    func testAFullWakeRunsTheSpotThatListsIt() async throws {
        try listening("[on]\n\"openspot.mac.wake\" = true")

        mac.heard?(.wake)

        try await wait("the run of the wake") { self.log("told") == ["openspot.mac.wake none"] }
    }

    func testADisplayThatGoesDarkAndLightsRunsTheSpotWithItsName() async throws {
        mac.lit = [builtIn, studio]
        try listening("[on]\n\"openspot.display.sleep\" = true\n\"openspot.display.wake\" = true")

        mac.lit = [builtIn]
        mac.heard?(.displays)
        try await wait("the run of the dark display") { self.log("told") == ["openspot.display.sleep Studio Display"] }
        mac.lit = [builtIn, studio]
        mac.heard?(.displays)

        try await wait("the run of the lit display") { self.log("told") == ["openspot.display.sleep Studio Display", "openspot.display.wake Studio Display"] }
    }

    func testADisplayEventWithAPatternRunsOnlyForADisplayThatMatches() async throws {
        mac.lit = [builtIn, studio]
        try listening("[on]\n\"openspot.display.sleep\" = \"^Studio\"")

        mac.lit = []
        mac.heard?(.displays)

        try await wait("the run of the dark display") { self.log("told") == ["openspot.display.sleep Studio Display"] }
        try await allEnded()
        XCTAssertEqual(log("told"), ["openspot.display.sleep Studio Display"])
    }

    func testTheMacIsWatchedForSleepOnlyWhileASpotListsOneOfItsEvents() throws {
        try listening("[on]\n\"openspot.mac.wake\" = true")
        XCTAssertEqual(mac.watches.last?.watches(EventName.macWake), true)
        XCTAssertTrue(runs.watchesSleep)

        try script(toml: "[on]\n\"openspot.panel.open\" = true")
        _ = try scanned()
        runs.watchMac()

        XCTAssertEqual(mac.watches.last?.watches(EventName.macWake), false)
        XCTAssertFalse(runs.watchesSleep)
    }

    func testASpotThatListsTheSleepWithoutPowerIsRefused() throws {
        try script(toml: "[on]\n\"openspot.mac.sleep\" = true")

        let refused = try KeptScan.shared.load(SpotsFolder(url: folder)).result(hosted: []).refused

        XCTAssertEqual(refused.count, 1)
        XCTAssertTrue(refused.first?.reason.contains("needs power in uses") == true, refused.first?.reason ?? "")
    }

    func testASpotOfActingEventsAloneShowsNothingByItself() throws {
        try script(toml: "[on]\n\"openspot.display.wake\" = true")

        let spot = try sheet().spot

        XCTAssertEqual(spot.triggers.aloneEvents, [EventName.displayWake])
        XCTAssertEqual(spot.triggers.events, [])
        XCTAssertTrue(spot.triggers.runsAlone)
    }
}
