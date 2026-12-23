import XCTest
@testable import OpenspotCore

@MainActor
final class AccessListTests: XCTestCase {
    private var root: URL!
    private var spots: URL!
    private var core: URL!
    private let reads = FakeReads()
    private let accesses = FakeAccesses()
    private let clock = FakeClock()

    private var environment: [String: String] {
        ["OPENSPOT_CONFIG": root.path, "OPENSPOT_SPOTS": spots.path, "OPENSPOT_CORE": core.path]
    }

    override func setUp() async throws {
        root = try temporaryFolder()
        spots = root.appendingPathComponent("spots", isDirectory: true)
        core = root.appendingPathComponent("core", isDirectory: true)
        try FileManager.default.createDirectory(at: spots, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: core, withIntermediateDirectories: true)
        try "#!/bin/sh\nopenspot power lid-closed\n".writeScript(to: spots.spotFile("lid"), toml: "title = 'Lid'\nuses = { power = '' }")
        try "#!/bin/sh\nopenspot screen record start display mic \"$1\"\nopenspot clipboard copy\n".writeScript(to: spots.spotFile("shot"), toml: "title = 'Shot'\nuses = { record = '', clipboard = '' }")
        try "#!/bin/sh\nopenspot color pick\n".writeScript(to: spots.spotFile("pick"), toml: "title = 'Pick'\nuses = { color = '' }")
        try "#!/bin/sh\n".writeScript(to: spots.spotFile("plain"), toml: "title = 'Plain'")
    }

    private func api(runs: SpotRuns? = nil) -> CommandAPI {
        CommandAPI(mac: Mac(apps: reads, reads: reads, accesses: accesses), places: .test(environment), runs: runs)
    }

    private func call(_ arguments: [String], api: CommandAPI, from spot: Spot? = nil, runs: SpotRuns? = nil) async throws -> CommandAnswer {
        let request = CommandRequest(arguments: arguments, folder: root.path, caller: spot.flatMap { spot in runs.map { $0.callers.issue(for: spot) } })
        let parsed = api.admit(try XCTUnwrap(api.call(of: request)), request: request)
        let work = try XCTUnwrap(api.work(for: parsed, request: request))
        return await work()
    }

    private func records(_ text: String) -> [String: [String: String]] {
        var found: [String: [String: String]] = [:]
        for block in text.components(separatedBy: "\n\n") {
            let fields = Dictionary(block.split(separator: "\n").map { line in
                let parts = line.split(separator: "=", maxSplits: 1).map(String.init)
                return (parts[0], parts.count > 1 ? parts[1] : "")
            }) { first, _ in first }
            if let item = fields["item"] { found[item] = fields }
        }
        return found
    }

    func testASpotNeedsTheAccessOfEachCallOfItsOwnUsesAndMayNeedTheRest() throws {
        let script = spots.spotFile("film")
        try "#!/bin/sh\n".writeScript(to: script, toml: "uses = { paste = '', screen = '', calendar = '' }")
        let spot = try XCTUnwrap(try SpotsFolder(url: spots).scan().spots.first { $0.id == "film" })

        let standing = SpotStanding(spot, statuses: [:], last: [:], refused: [:])

        XCTAssertEqual(standing.needs, [.accessibility, .screen, .calendars])
        XCTAssertEqual(standing.maybe, [.automation])
    }

    func testOnlyARecordingMayAskForTheCameraTheMicrophoneAndTheKeys() throws {
        let script = spots.spotFile("tape")
        try "#!/bin/sh\n".writeScript(to: script, toml: "uses = { record = '' }")
        let spot = try XCTUnwrap(try SpotsFolder(url: spots).scan().spots.first { $0.id == "tape" })

        let standing = SpotStanding(spot, statuses: [:], last: [:], refused: [:])

        XCTAssertEqual(standing.needs, [.screen])
        XCTAssertEqual(standing.maybe, [.camera, .microphone, .input])
    }

    func testAnActionNeedsItsAccessAloneSoTheSpotOpensAndTheActionLocks() throws {
        let script = spots.spotFile("type")
        try "#!/bin/sh\n".writeScript(to: script, toml: "uses = { clipboard = '' }\n\n[actions.paste]\nuses = { paste = '' }")
        let spot = try XCTUnwrap(try SpotsFolder(url: spots).scan().spots.first { $0.id == "type" })

        let denied = SpotStanding(spot, statuses: [.accessibility: .denied], last: [:], refused: [:])
        let allowed = SpotStanding(spot, statuses: [.accessibility: .allowed], last: [:], refused: [:])

        XCTAssertEqual(denied.readiness, .ready)
        XCTAssertEqual(denied.lock.actions, ["paste": [.accessibility]])
        XCTAssertEqual(allowed.lock.actions, [:])
        XCTAssertEqual(spot.uses, [.clipboard, .paste])
        XCTAssertEqual(denied.uses.map(\.id), [.clipboard, .paste])
    }

    func testAKnownMissingAccessNeedsAccessBeforeThePastUsesAreReadAndAnUnreadOneWaits() throws {
        let script = spots.spotFile("typist")
        try "#!/bin/sh\n".writeScript(to: script, toml: "uses = { paste = '' }")
        let spot = try XCTUnwrap(try SpotsFolder(url: spots).scan().spots.first { $0.id == "typist" })

        XCTAssertEqual(SpotStanding(spot, statuses: [.accessibility: .denied], last: [:], refused: nil).readiness, .access)
        XCTAssertEqual(SpotStanding(spot, statuses: [.accessibility: .allowed], last: [:], refused: nil).readiness, .unread)
        XCTAssertEqual(SpotStanding(spot, statuses: [:], last: [:], refused: [:]).readiness, .unread)
        XCTAssertEqual(SpotStanding(spot, statuses: [.accessibility: .allowed], last: [:], refused: [:]).readiness, .ready)
    }

    func testAKnownMissingAccessNeedsAccessWhileAnotherIsUnread() throws {
        let script = spots.spotFile("film")
        try "#!/bin/sh\n".writeScript(to: script, toml: "uses = { paste = '', screen = '' }")
        let spot = try XCTUnwrap(try SpotsFolder(url: spots).scan().spots.first { $0.id == "film" })

        XCTAssertEqual(SpotStanding(spot, statuses: [.screen: .denied], last: [:], refused: [:]).readiness, .access)
        XCTAssertEqual(SpotStanding(spot, statuses: [.screen: .allowed], last: [:], refused: [:]).readiness, .unread)
    }

    func testTheBannerOfASpotThatLacksAnAccessSpeaksInTheWordsOfTheAsk() throws {
        let script = spots.spotFile("typist")
        try "#!/bin/sh\n".writeScript(to: script, toml: "uses = { paste = '' }")
        let spot = try XCTUnwrap(try SpotsFolder(url: spots).scan().spots.first { $0.id == "typist" })

        let banner = try XCTUnwrap(SpotStanding(spot, statuses: [.accessibility: .denied], last: [:], refused: [:]).banner)

        XCTAssertEqual(banner.title, "Typist needs permission")
        XCTAssertEqual(banner.line, "Reads selected text, types for you and moves windows")
    }

    func testAccessListPrintsEachOfTheTenAccessesWithTheSpotsThatNeedItAndNeverAsks() async throws {
        reads.set(trust: .unasked)
        accesses.set(.accessibility, to: .unasked)
        accesses.set(.helper, to: .denied)
        accesses.set(.camera, to: .unasked)

        let answer = try await call(["access", "list"], api: api())
        let found = records(answer.output)

        XCTAssertEqual(answer.code, 0, answer.errors)
        XCTAssertEqual(Set(found.keys), ["accessibility", "automation", "screen", "calendars", "reminders", "camera", "microphone", "input", "helper", "bluetooth"])
        XCTAssertEqual(found["helper"], ["item": "helper", "title": "Keep-awake helper", "access": "denied", "spots": "lid"])
        XCTAssertEqual(found["screen"], ["item": "screen", "title": "Screen Recording", "access": "allowed", "spots": "shot"])
        XCTAssertEqual(found["camera"], ["item": "camera", "title": "Camera", "access": "unasked", "maybe": "shot"])
        XCTAssertEqual(found["accessibility"], ["item": "accessibility", "title": "Accessibility", "access": "unasked"])
        XCTAssertTrue(answer.output.hasSuffix("app=com.apple.finder\npath=/Applications/Finder.app\naccess=allowed\n\napp=accessibility\naccess=unasked\n"), answer.output)
        XCTAssertFalse(reads.asks.contains { $0.hasSuffix("true") }, reads.asks.joined(separator: ", "))
    }

    func testAutomationIsAllowedOnceTheDefaultBrowserAndFinderAllowItAndTheListStillShowsEachBrowser() async throws {
        reads.set(installed: ["com.apple.Safari", "com.google.Chrome"], access: ["com.apple.Safari": .denied], browser: "com.google.Chrome")

        let answer = try await call(["access", "list"], api: api())
        let apps = TextBlock.blocks(in: answer.output).compactMap { $0.value("app") }

        XCTAssertEqual(apps, ["com.apple.Safari", "com.google.Chrome", "com.apple.finder", "accessibility"])
        XCTAssertEqual(records(answer.output)["automation"]?["access"], "allowed")
    }

    func testAutomationIsDeniedWhenAnyAppItReadsIsDenied() async throws {
        reads.set(access: ["com.apple.finder": .denied])

        let answer = try await call(["access", "list"], api: api())

        XCTAssertEqual(records(answer.output)["automation"]?["access"], "denied")
    }

    func testSpotListPrintsTheStateUsesAndMissingAccessOfEachSpot() async throws {
        accesses.set(.helper, to: .denied)
        accesses.set(.screen, to: .denied)

        let answer = try await call(["spot", "list"], api: api())
        let found = records(answer.output)

        XCTAssertEqual(found["lid"]?["state"], "access")
        XCTAssertEqual(found["lid"]?["uses"], "power")
        XCTAssertEqual(found["lid"]?["needs"], "helper")
        XCTAssertEqual(found["shot"]?["state"], "access")
        XCTAssertEqual(found["shot"]?["uses"], "clipboard,record")
        XCTAssertEqual(found["shot"]?["needs"], "screen")
        XCTAssertEqual(found["pick"]?["state"], "ready")
        XCTAssertNil(found["pick"]?["needs"])
        XCTAssertEqual(found["plain"]?["state"], "ready")
        XCTAssertNil(found["plain"]?["uses"])
    }

    func testSpotListPrintsUnderEachUseTheAccessItsCallsNeedAllowedOrNot() async throws {
        accesses.set(.screen, to: .allowed)

        let answer = try await call(["spot", "list"], api: api())
        let found = records(answer.output)

        XCTAssertEqual(found["shot"]?["access.record"], "screen")
        XCTAssertEqual(found["shot"]?["maybe.record"], "camera,microphone,input")
        XCTAssertNil(found["shot"]?["access.clipboard"])
        XCTAssertEqual(found["lid"]?["access.power"], "helper")
        XCTAssertNil(found["pick"]?["access.color"])
    }

    func testTheCoreListPrintsTheStateAndTheLastUseOfEachCoreSpot() async throws {
        try "#!/bin/sh\nopenspot power lid-closed\n".writeScript(to: core.appendingPathComponent("awake.spot/awake.sh"), toml: "uses = { power = '', attachment = '' }")
        let script = core.appendingPathComponent("frame.spot/frame.sh")
        try "#!/bin/sh\nopenspot window frame\n".writeScript(to: script, toml: "title = 'Frame'\nuses = { windows = '' }")
        accesses.set(.helper, to: .denied)
        let runs = SpotRuns(clock: clock.value, stats: root.appendingPathComponent("stats", isDirectory: true))
        let api = api(runs: runs)
        let frame = Spot(id: "frame", name: "Frame", url: script, dataName: "frame", uses: [.windows])

        _ = try await call(["window", "frame"], api: api, from: frame, runs: runs)
        let found = records(try await call(["spot", "list", "--core"], api: api).output)

        XCTAssertEqual(found["awake"]?["state"], "access")
        XCTAssertEqual(found["awake"]?["uses"], "attachment,power")
        XCTAssertEqual(found["awake"]?["needs"], "helper")
        XCTAssertEqual(found["frame"]?["last.windows"], "1970-01-01T00:16:40Z")
    }

    func testTheLastUseOfAnAdmittedCallShowsInTheListAndSurvivesARestart() async throws {
        let stats = root.appendingPathComponent("stats", isDirectory: true)
        accesses.set(.screen, to: .denied)
        let runs = SpotRuns(clock: clock.value, stats: stats)
        let api = api(runs: runs)
        let shot = Spot(id: "shot", name: "Shot", url: spots.spotFile("shot"), dataName: "shot", uses: [.screen, .windows, .clipboard])

        _ = try await call(["window", "frame"], api: api, from: shot, runs: runs)
        let listed = try await call(["spot", "list"], api: api)
        runs.usage.flush()
        let restarted = SpotRuns(clock: clock.value, stats: stats)
        let again = try await call(["spot", "list"], api: self.api(runs: restarted))

        XCTAssertEqual(records(listed.output)["shot"]?["last.windows"], "1970-01-01T00:16:40Z")
        XCTAssertNil(records(listed.output)["shot"]?["last.clipboard"])
        XCTAssertEqual(records(again.output)["shot"]?["last.windows"], "1970-01-01T00:16:40Z")
    }

    func testARefusedUseShowsAsReviewUntilItIsAllowed() async throws {
        let runs = SpotRuns(clock: clock.value, stats: root.appendingPathComponent("stats", isDirectory: true))
        let api = api(runs: runs)
        let plain = Spot(id: "plain", name: "Plain", url: spots.spotFile("plain"), dataName: "plain")
        try #"[{"source":"/x/plain","paths":["plain.spot"],"uses":[],"canDo":[]}]"#.write(to: root.appendingPathComponent("spots.lock"), atomically: true, encoding: .utf8)

        let refused = try await call(["clipboard", "copy"], api: api, from: plain, runs: runs)
        try await wait("the refusal kept") { runs.usage.days(1, at: runs.clock.now()).first?.uses.isEmpty == false }
        let listed = records(try await call(["spot", "list"], api: api).output)
        _ = try await call(["spot", "allow", "plain", "clipboard"], api: api)
        let allowed = records(try await call(["spot", "list"], api: api).output)

        XCTAssertEqual(refused.code, 1)
        XCTAssertEqual(listed["plain"]?["state"], "review")
        XCTAssertEqual(listed["plain"]?["refused"], "clipboard")
        XCTAssertEqual(allowed["plain"]?["state"], "ready")
        XCTAssertNil(allowed["plain"]?["refused"])
        XCTAssertEqual(allowed["plain"]?["uses"], "clipboard")
    }
}
