import CryptoKit
import XCTest
@testable import OpenspotCore

@MainActor
final class RemoteSpotRunTests: SpotRunsCase {
    private static let uses = "[uses]\nnetwork = 'Runs on a server.'\n"

    private func address() -> String {
        "https://\(UUID().uuidString.lowercased()).example.com/spots/cities"
    }

    private func remote(_ main: String, _ toml: String = uses) throws -> Spot {
        let folder = folder.appendingPathComponent("cities.spot")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try "main = '\(main)'\n\(toml)".write(to: folder.appendingPathComponent(Manifest.fileName), atomically: true, encoding: .utf8)
        runs.fetch = Fetch(configuration: FakeWeb.configuration)
        return try XCTUnwrap(try scanned().scripts.first { $0.id == "cities" })
    }

    private func serve(_ url: String, _ status: Int = 200, body: String) {
        FakeWeb.answers.withLock { $0[url] = .init(status: status, body: Data(body.utf8), headers: [:]) }
    }

    private func sent(to url: String) throws -> URLRequest {
        try XCTUnwrap(FakeWeb.asked.withLock { $0.last { $0.url?.absoluteString == url } })
    }

    private func body(of request: URLRequest) throws -> String {
        let stream = try XCTUnwrap(request.httpBodyStream)
        stream.open()
        defer { stream.close() }
        var bytes = Data()
        var chunk = [UInt8](repeating: 0, count: 4096)
        while case let count = stream.read(&chunk, maxLength: chunk.count), count > 0 { bytes.append(contentsOf: chunk.prefix(count)) }
        return String(decoding: bytes, as: UTF8.self)
    }

    private func reason(_ spot: Spot, _ word: String = "press") async -> String {
        do {
            return "answered \(try await runs.answer(of: spot, word, limit: 60))"
        } catch {
            return SpotError.reason(of: error)
        }
    }

    func testEachWordIsOnePostOfItsLinesAndTheAnswerIsItsFrame() async throws {
        let url = address()
        serve(url, body: "item=tokyo\ntitle=Tokyo\n")
        let spot = try remote(url)

        let text = try await runs.answer(of: spot, "press", input: "input.openspot.item=tokyo\n", limit: 60)

        XCTAssertEqual(text, "item=tokyo\ntitle=Tokyo\n")
        let request = try sent(to: url)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertNil(request.value(forHTTPHeaderField: "Authorization"))
        XCTAssertEqual(try body(of: request), "arg=press\ninput.openspot.item=tokyo\n")
    }

    func testASheetShowsTheItemsOfTheServerAndSendsItsSettingsButNoSecret() async throws {
        let url = address()
        serve(url, body: "item=tokyo\ntitle=Tokyo\n")
        _ = try remote(url, Self.uses + "[settings]\ntoken = 'secret'\nzone = { type = 'text', default = 'UTC' }\n[on]\n'openspot.sheet.open' = true\n")
        let run = try sheet("cities")

        run.open {}
        try await wait("the items") { run.list.shown.map(\.title) == ["Tokyo"] }

        let sent = try body(of: sent(to: url))
        XCTAssertTrue(sent.hasPrefix("arg=show\n"), sent)
        XCTAssertTrue(sent.contains("setting.zone=UTC\n"), sent)
        XCTAssertFalse(sent.contains("token"), sent)
    }

    private func serveInParts(_ url: String, _ early: String, then whole: String) {
        FakeWeb.answers.withLock { $0[url] = .init(status: 200, body: Data("\(early)\n---\n".utf8), headers: ["X-Content-Type-Options": "nosniff"], rest: Data(whole.utf8)) }
    }

    private static let customer = "frame=\ntitle=Alice\n\nbox=all\nrole=list\n\nbox=orders\nparent=all\ntitle=Orders\n\nitem=lamp\nparent=orders\ntitle=Lamp, paid\n\nbox=plans\nparent=all\ntitle=Plans\n"
    private static let early = customer + "loading=true\n\nitem=wait\nparent=plans\ntitle=Loading…\nloading=true\nselectable=false\n"
    private static let whole = customer + "\nitem=pro\nparent=plans\ntitle=Pro\n"

    func testAPageShowsAtOnceAndItsSlowPartFollowsInTheSameAnswer() async throws {
        let url = address()
        serveInParts(url, Self.early, then: Self.whole)
        _ = try remote(url, Self.uses + "[on]\n'openspot.sheet.open' = true\n'openspot.parts' = true\n")
        let run = try sheet("cities")

        runs.panelOpened()
        run.open {}
        try await wait("the early page") { run.list.shown.map(\.title) == ["Lamp, paid", "Loading…"] }
        XCTAssertEqual(run.list.sectionStarts, ["lamp": "Orders", "wait": "Plans"])
        XCTAssertTrue(try body(of: sent(to: url)).contains("input.openspot.parts=true\n"))
        FakeWeb.finish(url)

        try await wait("the whole page") { run.list.shown.map(\.title) == ["Lamp, paid", "Pro"] }
        XCTAssertEqual(FakeWeb.asked.withLock { $0.count { $0.url?.absoluteString == url } }, 1)
    }

    func testAPageReadAgainKeepsItsSlowPartUntilTheNewOneComes() async throws {
        let url = address()
        serve(url, body: Self.whole)
        _ = try remote(url, Self.uses + "[on]\n'openspot.sheet.open' = true\n'openspot.parts' = true\n")
        let run = try sheet("cities")
        runs.panelOpened()
        run.open {}
        try await wait("the whole page") { run.list.shown.count == 2 && !run.isShowing }
        serveInParts(url, Self.early.replacingOccurrences(of: "paid", with: "refunded"), then: Self.whole)

        run.show(need: .change)

        try await wait("the early page") { run.list.shown.map(\.title) == ["Lamp, refunded", "Pro"] }
        FakeWeb.finish(url)
        try await wait("the end") { run.list.shown.first?.title == "Lamp, paid" }
    }

    func testAPageThatComesBackShowsItsSlowPartAtOnce() async throws {
        let url = address()
        serve(url, body: Self.whole)
        _ = try remote(url, Self.uses + "[on]\n'openspot.sheet.open' = true\n'openspot.parts' = true\n")
        let run = try sheet("cities")
        runs.panelOpened()
        run.open {}
        try await wait("the whole page") { run.list.shown.count == 2 && !run.isShowing }
        run.show(FlowSheet(spot: "cities", route: "lamp"))
        try await wait("the next page") { !run.isShowing && run.list.shown.count == 2 }
        serveInParts(url, Self.early, then: Self.whole)

        run.show(FlowSheet(spot: "cities"))
        let asked = FakeWeb.asked.withLock { $0.count { $0.url?.absoluteString == url } }
        try await wait("the ask") { FakeWeb.asked.withLock { $0.count { $0.url?.absoluteString == url } } >= asked }

        XCTAssertEqual(run.list.shown.map(\.title), ["Lamp, paid", "Pro"])
        FakeWeb.finish(url)
    }

    func testACallThatTheAppRefusesIsLoggedAndKeptAsAFailure() async throws {
        let url = address()
        _ = try remote(url, Self.uses + "[actions.plan]\ninputs.hour = { type = 'number', required = true }\n[on]\n'openspot.sheet.open' = true\n")
        let run = try sheet("cities")
        var records: [CallLog.Record] = []
        runs.onCall = { records.append($0) }

        run.pressKey("plan")

        try await wait("the record") { records.contains { $0.arguments == ["plan"] } }
        XCTAssertEqual(records.first { $0.arguments == ["plan"] }?.ending, "plan needs hour, which is a number. To ask people for it, Cities prints a form when it's missing.")
        let query = try TimelineSearch(text: "tag:failure").query(from: Timeline.Query(spots: ["cities"]), at: clock.time)
        try await wait("the failure") { self.runs.timeline.list(query, at: self.clock.time)?.isEmpty == false }
        XCTAssertNil(FakeWeb.asked.withLock { $0.last { $0.url?.absoluteString == url } })
    }

    private func signIn(as key: AccountKey?) throws {
        let places = AppPlaces.test(["HOME": folder.appendingPathComponent("home").path, "OPENSPOT_CONFIG": folder.path])
        if let key { try places.account.keep(key) }
        runs.api = CommandAPI(mac: Mac(), places: places, app: FakeRunningApp(), runs: runs)
    }

    private func authorized(_ url: String) throws -> String {
        "[uses.network]\n\"\(try XCTUnwrap(RemoteSpot(text: url)?.host))\" = { why = \"Shows your cities.\", authorize = true }\n"
    }

    func testAWordToAServerThatTheSpotAuthorizesToIsSignedAsYou() async throws {
        let url = address()
        serve(url, body: "item=tokyo\n")
        let spot = try remote(url, try authorized(url))
        let key = try DemoAccount.alice.key()
        try signIn(as: key)

        _ = try await runs.answer(of: spot, "press", input: "input.x=1\n", limit: 60)

        let request = try sent(to: url)
        let header = try XCTUnwrap(request.value(forHTTPHeaderField: "Authorization"))
        let event = try NostrEvent(line: String(decoding: try XCTUnwrap(Data(base64Encoded: String(header.dropFirst("Nostr ".count)))), as: UTF8.self))
        XCTAssertEqual(event.publicKey, key.publicKey)
        XCTAssertEqual(event.value(of: "u"), url)
        XCTAssertEqual(event.value(of: "method"), "POST")
        XCTAssertEqual(event.value(of: "payload"), Data(SHA256.hash(data: Data(try body(of: request).utf8))).hex)
        XCTAssertTrue(event.isAuthentic)
    }

    func testADebugBuildSendsAPrivateSpotOfOpenspotsApiToLocalhostSignedAsYou() async throws {
        serve("http://localhost:8792/spots/private", body: "item=a\n")
        let spot = try remote("https://api.openspot.sh/spots/private", "[uses.network]\n\"api.openspot.sh\" = { why = \"Knows it is you.\", authorize = true }\n")
        runs.fetch = Fetch(configuration: FakeWeb.configuration, api: OpenspotServers.local.api)
        try signIn(as: try DemoAccount.alice.key())

        let answered = await reason(spot)

        XCTAssertEqual(answered, "answered item=a\n")
        let request = try sent(to: "http://localhost:8792/spots/private")
        XCTAssertNotNil(request.value(forHTTPHeaderField: "Authorization"))
    }

    func testASpotThatMustSignWithNoAccountSaysSoAndSendsNothing() async throws {
        let url = address()
        serve(url, body: "item=tokyo\n")
        let spot = try remote(url, try authorized(url))
        try signIn(as: nil)

        let refused = await reason(spot)

        XCTAssertEqual(refused, "Openspot has no account to authorize to \(try XCTUnwrap(spot.remoteSpot?.host)) with. Make one in Settings.")
        XCTAssertNil(FakeWeb.asked.withLock { $0.first { $0.url?.absoluteString == url } })
    }

    func testAServerThatRefusesTheAccountShowsItsWhy() async throws {
        let url = address()
        serve(url, 403, body: #"{ "error": "Only the admins of this server can use it." }"#)
        let spot = try remote(url, try authorized(url))
        try signIn(as: try DemoAccount.bob.key())

        let refused = await reason(spot)

        XCTAssertEqual(refused, "Only the admins of this server can use it.")
    }

    func testTheLogOfACallNamesTheServerItsStatusAndItsTime() async throws {
        let url = address()
        serve(url, 404, body: #"{ "error": "No spot is called cities." }"#)
        _ = try remote(url, Self.uses + "[on]\n'openspot.sheet.open' = true\n")
        let run = try sheet("cities")
        var records: [CallLog.Record] = []
        runs.onCall = { records.append($0) }

        run.open {}

        try await wait("the record") { !records.isEmpty }
        let text = records[0].text(within: 10_000)
        XCTAssertTrue(text.contains("request:\nPOST \(url) · 404 · "), text)
        XCTAssertTrue(text.contains(" s\n"), text)
    }

    func testARefusalSaysItsWhyAndOneWithNoWordsNamesTheHost() async throws {
        let url = address()
        let spot = try remote(url)
        let host = try XCTUnwrap(spot.remoteSpot?.host)

        serve(url, 404, body: #"{ "error": "No spot is called cities." }"#)
        let named = await reason(spot)
        serve(url, 502, body: "<html>Bad gateway</html>")
        let bare = await reason(spot)

        XCTAssertEqual(named, "No spot is called cities.")
        XCTAssertEqual(bare, "\(host) answered 502.")
    }

    func testTheWorkerAnswersWhatTheAppAnswersForTheCallsOfCities() async throws {
        struct Vector: Decodable { let now: Double, body: String, frame: String }
        let source = try String(contentsOf: Repo.root.appendingPathComponent("examples/cities.spot/cities.js"), encoding: .utf8)
        let toml = try String(contentsOf: Repo.root.appendingPathComponent("examples/cities.spot/spot.toml"), encoding: .utf8)
        let lines = try String(contentsOf: Repo.root.appendingPathComponent("app/Tests/Vectors/cities.jsonl"), encoding: .utf8).split(separator: "\n")
        let vectors = try lines.map { try JSONDecoder().decode(Vector.self, from: Data($0.utf8)) }
        XCTAssertGreaterThan(vectors.count, 8)

        for (index, vector) in vectors.enumerated() {
            let spots = folder.appendingPathComponent("at-\(index)")
            let place = spots.appendingPathComponent("cities.spot")
            try FileManager.default.createDirectory(at: place, withIntermediateDirectories: true)
            try toml.write(to: place.appendingPathComponent(Manifest.fileName), atomically: true, encoding: .utf8)
            try "Date.now = () => \(Int(vector.now))\n\(source)".write(to: place.appendingPathComponent("cities.js"), atomically: true, encoding: .utf8)
            let spot = try XCTUnwrap(try SpotsFolder(url: spots).scan().scripts.first)
            let word = try XCTUnwrap(vector.body.split(separator: "\n").first?.split(separator: "=").last.map(String.init))
            let input = vector.body.split(separator: "\n").dropFirst().map { "\($0)\n" }.joined()
            let script = InlineScript(spot: spot, api: nil, base: environment)
            defer { script.end() }
            let call = InlineCall(arguments: [word], input: input, reason: nil, limit: 60, clock: clock.value)
            script.send(call)

            switch await call.outcome() {
            case .frame(let text): XCTAssertEqual(text, vector.frame, vector.body)
            case .failed(let error): XCTAssertEqual("error=\(SpotError.reason(of: error))\n", vector.frame, vector.body)
            case .dropped: XCTFail("\(vector.body) was dropped")
            }
        }
    }

    func testAServerThatCannotBeReachedSaysWhyAndTheNextWordWorks() async throws {
        let url = address()
        let spot = try remote(url)
        serve(url, 0, body: "")

        let failed = await reason(spot)
        serve(url, body: "item=a\n")
        let answered = await reason(spot)

        XCTAssertEqual(failed, "The Mac is offline, so Openspot cannot reach \(try XCTUnwrap(spot.remoteSpot?.host)).")
        XCTAssertEqual(answered, "answered item=a\n")
    }

    func testASpotOnAServerUsesTheNetworkWithoutNamingIt() async throws {
        let url = address()
        serve(url, body: "item=a\n")
        let spot = try remote(url, "")

        let answered = await reason(spot)

        XCTAssertEqual(answered, "answered item=a\n")
        XCTAssertTrue(spot.uses.contains(.network))
    }

    func testTheTerminalRunsAWordOfTheServerAndFailsWithItsWhy() async throws {
        let url = address()
        let spot = try remote(url)
        func run() async -> (TerminalRun.End, [String]) {
            var frames: [String] = []
            let end = await TerminalRun(
                spot: spot, handler: "press", input: nil, inputs: [.init(key: "x", value: "1")], settings: [], chosen: [:], callers: nil,
                environment: nil, folder: nil, fetch: Fetch(configuration: FakeWeb.configuration)
            ).start { frames.append($0) }
            return (end, frames)
        }

        serve(url, body: "item=a\n")
        let good = await run()
        XCTAssertEqual(try body(of: sent(to: url)), "arg=press\ninput.x=1\n")
        serve(url, 400, body: #"{ "error": "The body names no word." }"#)
        let bad = await run()

        XCTAssertEqual(good.0, .init(code: 0, errors: ""))
        XCTAssertEqual(good.1, ["item=a\n"])
        XCTAssertEqual(bad.0, .init(code: 1, errors: "The body names no word.\n"))
    }

    func testAnAddressTakesHttpsFromAnyHostAndHttpOnlyFromLocalhost() throws {
        for (text, host) in [("https://example.com/spots/a", "example.com"), ("http://localhost:8792/spots/a", "localhost:8792")] {
            let manifest = Manifest(text: "main = '\(text)'", folder: "a.spot")
            XCTAssertEqual(manifest.remoteSpot?.host, host)
        }
        for text in ["http://example.com/spots/a", "http://localhost/spots/a", "ftp://example.com/a", "https://me:pass@example.com/a", "https://"] {
            let manifest = Manifest(text: "main = '\(text)'", folder: "a.spot")
            XCTAssertNil(manifest.remoteSpot, text)
            XCTAssertThrowsError(try manifest.script("a.sh"), text) { XCTAssertTrue(SpotError.reason(of: $0).contains("takes an https address"), "\($0)") }
        }
    }

    func testTheCheckNamesEachKeyThatCannotGoWithAnAddressAndTheLoadLeavesItOut() async throws {
        let url = address()
        serve(url, body: "item=a\n")
        let top = "views = ['week.swift']\nbuild = 'touch \(path("built"))'\ntest = 'true'\nstay = true\nfiles = ['/tmp']\n"
        let spot = try remote(url, top + Self.uses + "[bindings]\nclock = { spot = 'clock' }\n")

        let faults = await SpotCheck(folder: SpotsFolder(url: folder), environment: environment).faults()

        for key in ["views", "build", "test", "stay", "files", "bindings"] {
            XCTAssertTrue(faults.contains { $0.contains("runs on a server, so its spot.toml takes no \(key).") }, "\(key) \(faults)")
        }
        XCTAssertEqual(spot.mode, .remoteSpot)
        XCTAssertEqual(spot.views, [:])
        XCTAssertEqual(spot.bindings, [])
        XCTAssertEqual(spot.settings, [])
        XCTAssertFalse(exists("built"))
    }

    func testASpotOnAServerWhoseFileCannotLoadSaysWhy() throws {
        let place = folder.appendingPathComponent("cities.spot")
        try FileManager.default.createDirectory(at: place, withIntermediateDirectories: true)
        try "main = '\(address())'\n[bindings]\nclock = 'clock'\n".write(to: place.appendingPathComponent(Manifest.fileName), atomically: true, encoding: .utf8)

        let refused = try SpotsFolder(url: folder).scan().refused

        XCTAssertEqual(refused.map(\.file), ["cities"])
        XCTAssertTrue(refused.first?.reason.contains("[bindings] clock takes a table") == true, "\(refused)")
    }

    func testTheReviewNamesTheServerAndAnUpdateThatMovesToAnotherAsksAgain() throws {
        func package(_ host: String) throws -> SpotPackage {
            try SpotPackage(naming: [.init(path: "cities.spot/spot.toml", isExecutable: false, contents: Data("main = 'https://\(host)/spots/cities'\ntitle = 'Cities'\n\(Self.uses)".utf8))])
        }
        let spots = folder.appendingPathComponent("spots")
        let first = try ReviewSpot(spot: package("one.example.com"), folder: spots)
        try package("one.example.com").add(to: spots)
        let moved = try ReviewSpot(spot: package("two.example.com"), folder: spots)

        XCTAssertEqual(first.name, "Cities")
        XCTAssertEqual(first.canDo.facts.first, CanDoFact("remote.one.example.com", symbol: "server.rack", words: "one.example.com", detail: "Runs this spot, and gets what you give it.", row: .sends))
        XCTAssertTrue(first.canDo.keys.contains("sends.remote.one.example.com"), "\(first.canDo.keys)")
        XCTAssertTrue(first.summary.contains("Runs on\none.example.com\n"), first.summary)
        XCTAssertFalse(moved.canDo.keys.contains("sends.remote.one.example.com"), "\(moved.canDo.keys)")
    }
}
