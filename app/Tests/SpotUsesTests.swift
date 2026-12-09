import XCTest
@testable import OpenspotCore

@MainActor
final class SpotUsesTests: SpotRunsCase {
    private var config: URL!
    private var client: URL!
    private var socket: CommandSocket?
    private var toasts: [String] = []

    override func setUp() async throws {
        try await super.setUp()
        config = try temporaryFolder(named: "ou-\(UUID().uuidString.prefix(8))")
        client = folder.appendingPathComponent("A.app/Contents/Helpers/openspot")
        try BuiltClient.copy(to: client)
        let api = CommandAPI(mac: Mac(), places: .test(["OPENSPOT_CONFIG": config.path]), app: FakeRunningApp(), runs: runs)
        runs.api = api
        socket = try XCTUnwrap(CommandSocket(folder: config, api: api))
        runs.onReport = { [unowned self] _, report in
            if case .toast(let note) = report { toasts.append(note.words) }
        }
    }

    override func tearDown() async throws {
        socket?.close()
        try await super.tearDown()
    }

    private func lister(toml: String = "") throws {
        try script(toml: toml, "[ \"$1\" = show ] && exit 0\nOPENSPOT_CONFIG='\(config.path)' '\(client.path)' setting list > /dev/null && echo done >> '\(path("done"))'")
    }

    private func press() async throws {
        let count = log("done").count
        let run = try XCTUnwrap(runs.byID["script"])
        run.pressCard()
        try await wait("the call") { self.log("done").count == count + 1 }
        try await allEnded()
        try await wait("the end of the call in the sheet") { run.calls.isEmpty }
    }

    func testAnUndeclaredUseIsRefusedWithItsFixAndShowsOneToastADay() async throws {
        try caller("setting list")
        _ = try scanned()

        let (code, errors) = try await pressed()
        try await wait("the toast") { !self.toasts.isEmpty }
        _ = try await pressed()
        try await wait("the second refusal kept") { self.refusals == 2 }

        XCTAssertEqual(code, "1")
        XCTAssertEqual(errors, "Openspot stopped Script, because it read the settings of each spot without `spots` in the `uses` of its spot.toml.\nAdd it there, or run `openspot spot allow script spots`.\n")
        XCTAssertEqual(toasts, ["Openspot stopped Script from using `spots`, which its spot.toml does not name."])
        time += 24 * 60 * 60
        _ = try await pressed()
        try await wait("the toast of the next day") { self.toasts.count == 2 }
    }

    func testARefusalIsKeptWithTheStatsByItsSpotAndUse() async throws {
        try caller("setting list")
        _ = try scanned()

        _ = try await pressed()

        try await wait("the refusal kept") { Stats(days: self.runs.usage.days(1, at: self.time), spot: nil).refused["script"]?[.spots] != nil }
        XCTAssertEqual(Stats(days: runs.usage.days(1, at: time), spot: nil).refused["script"]?[.spots], time)
    }

    private func caller(toml: String = "", _ words: String) throws {
        try script(toml: "\(toml)\n\(TestSpot.command)", "[ \"$1\" = show ] && exit 0\nOPENSPOT_CONFIG='\(config.path)' '\(client.path)' \(words) > /dev/null 2> '\(path("errors"))'; echo $? >> '\(path("done"))'")
    }

    private var refusals: Int {
        runs.usage.days(1, at: time).flatMap(\.uses).count { !$0.declared }
    }

    private func pressed() async throws -> (code: String, errors: String) {
        try await press()
        return (log("done").last ?? "", (try? String(contentsOfFile: path("errors"), encoding: .utf8)) ?? "")
    }

    func testASpotCannotAllowAUse() async throws {
        try caller(toml: "uses = { spots = '' }", "spot allow script clipboard")
        _ = try scanned()

        let (code, errors) = try await pressed()

        XCTAssertEqual(code, "1")
        XCTAssertEqual(errors, "Script cannot allow a use. Only you can, with `openspot spot allow` in Terminal.\n")
    }

    func testASpotCannotRemoveASetting() async throws {
        try caller(toml: "uses = { spots = '' }", "setting remove --spot script token")
        _ = try scanned()

        let (code, errors) = try await pressed()

        XCTAssertEqual(code, "1")
        XCTAssertEqual(errors, "Script cannot remove a setting. Only you can, in Settings or with `openspot setting remove` in Terminal.\n")
    }

    func testASpotOfThePersonThatNamesTheAccountUseLosesIt() throws {
        try caller(toml: "uses = { account = '' }", "true")

        XCTAssertEqual(try scanned().scripts.first?.uses, [])
    }

    func testThePersonsCallInOrOutOfASandboxShowsNoToast() async throws {
        _ = try scanned()
        let plain = Process()
        plain.executableURL = client
        plain.arguments = ["setting", "list"]
        plain.environment = ["OPENSPOT_CONFIG": config.path, "PATH": "/usr/bin:/bin"]
        plain.standardOutput = FileHandle.nullDevice
        try plain.run()
        try await wait("the end of the call") { !plain.isRunning }
        let errors = folder.appendingPathComponent("errors")
        FileManager.default.createFile(atPath: errors.path, contents: nil)
        let shell = Process()
        shell.executableURL = URL(fileURLWithPath: "/usr/bin/sandbox-exec")
        shell.arguments = ["-p", "(version 1)(allow default)", client.path, "setting", "list"]
        shell.environment = ["OPENSPOT_CONFIG": config.path, "PATH": "/usr/bin:/bin"]
        shell.standardOutput = FileHandle.nullDevice
        shell.standardError = try FileHandle(forWritingTo: errors)

        try shell.run()
        try await wait("the end of the call") { !shell.isRunning }
        try caller("setting list")
        _ = try scanned()
        _ = try await pressed()
        try await wait("the refusal of the spot") { self.refusals == 1 }

        XCTAssertEqual(shell.terminationStatus, 0, (try? String(contentsOf: errors, encoding: .utf8)) ?? "")
        XCTAssertEqual(toasts, ["Openspot stopped Script from using `spots`, which its spot.toml does not name."])
    }

    func testOnlyASpotThatDeclaresFullAccessRunsOutsideTheSandbox() throws {
        let free = try SpotUse.set(["full-access"], of: "Apps")
        let spot = Spot(id: "apps", name: "Apps", url: folder.appendingPathComponent("apps.sh"), dataName: "apps", uses: free)
        let fenced = Spot(id: "music", name: "Music", url: folder.appendingPathComponent("music.sh"), dataName: "music", uses: [.network])

        XCTAssertNil(spot.fence(in: [:]))
        XCTAssertNotNil(fenced.fence(in: [:]))
    }

    func testADeclaredUseRunsAndShowsNoToast() async throws {
        try caller(toml: "uses = { spots = '' }", "setting list")
        _ = try scanned()

        let (code, _) = try await pressed()
        try await wait("the use counted") { self.runs.usage.counts["script"]?.calls.isEmpty == false }

        XCTAssertEqual(code, "0")
        XCTAssertEqual(toasts, [])
    }

    func testASpotThatClosesItsChannelIsStillKnownByItsProcessGroup() async throws {
        try script(toml: "", "OPENSPOT_CONFIG='\(config.path)' /bin/bash -c \"exec 11>&-; '\(client.path)' setting list\" > /dev/null; echo done >> '\(path("done"))'")
        _ = try scanned()

        try await press()

        try await wait("the toast") { !self.toasts.isEmpty }
        XCTAssertEqual(toasts, ["Openspot stopped Script from using `spots`, which its spot.toml does not name."])
    }

    func testAChildThatOutlivesItsSpotsProgramIsStoppedAndSendsNothing() async throws {
        try script(toml: TestSpot.command, "( \(untilRelease); OPENSPOT_CONFIG='\(config.path)' '\(client.path)' setting list > /dev/null; echo done >> '\(path("done"))' ) > /dev/null 2>&1 & echo $! > '\(path("child"))'")
        _ = try scanned()
        try XCTUnwrap(runs.byID["script"]).pressCard()
        try await wait("the start of the call") { self.log().count == 1 }
        try await allEnded()
        let child = try await pid("child")

        try await wait("the stop of the child") { kill(child, 0) != 0 }
        openGate()

        XCTAssertEqual(log("done"), [])
        XCTAssertTrue(toasts.isEmpty)
    }

    func testAReadIsKnownFromTheAppsRecordAndNotFromTheVariables() async throws {
        try script(toml: "", "OPENSPOT_CONFIG='\(config.path)' /usr/bin/env '\(client.path)' spot remove other > /dev/null 2> '\(path("errors"))'; echo $? >> '\(path("done"))'")
        let sheet = try sheet()
        runs.panelOpened()

        sheet.open {}

        try await wait("the read") { self.log("done").count == 1 }
        XCTAssertEqual(try String(contentsOfFile: path("errors"), encoding: .utf8), "`openspot spot remove` changes your spots folder, so it cannot run in a show. Run it from a pick or an action.\n")
    }

    func testAnUnknownUseRefusesTheSpot() throws {
        try script(toml: "uses = { camera = '' }")

        let reasons = try SpotsFolder(url: folder).scan().refused.map(\.reason)
        XCTAssertEqual(reasons.count, 1)
        XCTAssertTrue(reasons.first?.hasPrefix("Script has an unknown use in its uses: camera.") == true, reasons.description)
    }

    func testEachPowerCallNamesItsUse() {
        let cases: [([String], String?)] = [
            (["app", "quit"], "app"), (["setting", "set", "--spot", "openspot", "login", "true"], "app"), (["setting", "set", "--spot", "openspot", "panel-key", "cmd+k"], "app"),
            (["setting", "set", "--spot", "a", "menubar", "true"], "app"), (["update", "check"], "app"), (["spot", "add", "x"], "spots"),
            (["setting", "set", "--spot", "a", "enabled", "true"], "spots"), (["spot", "run", "a"], "spots"), (["spot", "log", "a"], "spots"),
            (["setting", "list"], "spots"), (["setting", "get", "--spot", "other", "k"], "spots"),
            (["setting", "get", "k"], nil), (["setting", "set", "k", "v"], nil), (["screen", "sources"], "screen"),
            (["window", "move", "0 0 1 1"], "windows"), (["clipboard", "copy"], "clipboard"), (["clipboard", "paste"], "paste"),
            (["clipboard", "read"], "clipboard"),
            (["calendar", "events"], "calendar"), (["reminders", "lists"], "reminders"), (["version"], nil),
            (["power", "lid-closed"], "power"), (["power", "readings"], nil),
            (["spot", "stats"], nil), (["spot", "list"], nil), (["event", "emit", "a.b"], nil)
        ]
        for (arguments, use) in cases {
            XCTAssertEqual(SpotUseCall(arguments: arguments, of: "own")?.use.rawValue, use, arguments.joined(separator: " "))
        }
        XCTAssertNil(SpotUseCall(arguments: ["setting", "get", "--spot", "record/inputs", "k"], of: "record"), "a script of the same folder is the same spot")
        XCTAssertNotNil(SpotUseCall(arguments: ["setting", "get", "--spot", "notes", "k"], of: "record"))
    }
}
