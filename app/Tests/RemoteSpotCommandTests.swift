import XCTest
@testable import OpenspotCore

@MainActor
final class RemoteSpotCommandTests: XCTestCase {
    private var root: URL!
    private var places: AppPlaces!
    private var server = ""

    override func setUp() async throws {
        root = try temporaryFolder()
        server = "https://\(UUID().uuidString.lowercased()).example.com"
        let trash = root.appendingPathComponent("trash", isDirectory: true)
        try FileManager.default.createDirectory(at: trash, withIntermediateDirectories: true)
        places = AppPlaces(
            environment: ["OPENSPOT_CONFIG": root.appendingPathComponent("config").path, "OPENSPOT_SPOTS": spots.path, "OPENSPOT_CORE": root.appendingPathComponent("core").path],
            home: root,
            defaults: UserDefaults(suiteName: "openspot-remote-\(UUID().uuidString)") ?? .standard,
            trash: { url in try FileManager.default.moveItem(at: url, to: trash.appendingPathComponent(UUID().uuidString + "-" + url.lastPathComponent)) },
            defaultConfig: nil,
            fetch: Fetch(configuration: FakeWeb.configuration, wait: 30)
        )
    }

    private var spots: URL { root.appendingPathComponent("spots", isDirectory: true) }

    private func serve(_ path: String, _ body: String, status: Int = 200) {
        FakeWeb.answers.withLock { $0[server + path] = .init(status: status, body: Data(body.utf8), headers: [:]) }
    }

    private func run(_ words: [String]) async throws -> CommandAnswer {
        let api = CommandAPI(mac: Mac(), places: places)
        return await (try XCTUnwrap(api.work(for: CommandRequest(arguments: words, folder: root.path))))()
    }

    private static let cities = "main = \"cities.js\"\ntitle = \"Cities\"\nicon = \"globe\"\n\n[on]\n\"openspot.panel.open\" = true\n"

    func testListPrintsEachSpotOfTheServerByItsAddress() async throws {
        serve("/spots", "frame=\n\nitem=cities\ntitle=Cities\ndetail=The time around the world\nicon=globe\n")

        let listed = try await run(["spot", "browse", server])

        XCTAssertEqual(listed.code, 0, listed.errors)
        XCTAssertEqual(listed.output, "frame=\ntitle=\(server.replacingOccurrences(of: "https://", with: ""))\n\nitem=\(server)/spots/cities\ntitle=Cities\ndetail=The time around the world\nicon=globe\n")
    }

    func testAServerTypedWithoutItsSchemeIsReadOverHttpsOrHttpOnLocalhost() async throws {
        serve("/spots", "frame=\n\nitem=cities\ntitle=Cities\n")
        FakeWeb.answers.withLock { $0["http://localhost:8792/spots"] = .init(status: 200, body: Data("frame=\n\nitem=clock\ntitle=Clock\n".utf8), headers: [:]) }

        let remote = try await run(["spot", "browse", server.replacingOccurrences(of: "https://", with: "")])
        let local = try await run(["spot", "browse", "localhost:8792"])

        XCTAssertEqual(remote.code, 0, remote.errors)
        XCTAssertTrue(remote.output.contains("item=\(server)/spots/cities\n"), remote.output)
        XCTAssertEqual(local.code, 0, local.errors)
        XCTAssertTrue(local.output.contains("item=http://localhost:8792/spots/clock\n"), local.output)
    }

    func testBrowseOfOneSpotPrintsItsSettingsAsTheFieldsOfAForm() async throws {
        serve("/spots/weather/spot.toml", "main = \"weather.js\"\ntitle = \"Weather\"\ndetail = \"Today's weather\"\n\n[settings]\ncity = { type = \"text\", title = \"City\", default = \"Berlin\" }\nunits = { type = \"choice\", options = [\"metric\", \"imperial\"] }\n")

        let browsed = try await run(["spot", "browse", "\(server)/spots/weather"])

        XCTAssertEqual(browsed.code, 0, browsed.errors)
        XCTAssertEqual(browsed.output, "item=\(server)/spots/weather\ntitle=Weather\ndetail=Today's weather\n\nfield=setting.city\ntitle=City\ntype=text\nvalue=Berlin\n\nfield=setting.units\ntitle=Units\ntype=choice\n\noption=metric\nparent=setting.units\ntitle=metric\n\noption=imperial\nparent=setting.units\ntitle=imperial\n")
    }

    func testListOfAServerThatDoesNotAnswerSaysWhy() async throws {
        serve("/spots", #"{ "error": "Nothing answers GET /spots." }"#, status: 404)

        let listed = try await run(["spot", "browse", server])
        let plain = try await run(["spot", "browse", "http://example.com"])

        XCTAssertEqual(listed.code, 1)
        XCTAssertEqual(listed.errors, "Nothing answers GET /spots.\n")
        XCTAssertEqual(plain.code, 2)
        XCTAssertTrue(plain.errors.contains("https"), plain.errors)
    }

    func testBrowseOfAServerThatNeverAnswersEndsWellWithinTheLimitOfAPage() async throws {
        let listed = try await run(["spot", "browse", server])

        XCTAssertEqual(listed.code, 1)
        XCTAssertEqual(listed.errors, "\(server.replacingOccurrences(of: "https://", with: "")) did not answer in \(Int(SpotCall.browseWait)) seconds.\n")
        XCTAssertLessThan(SpotCall.browseWait, SpotRuns.showLimit / 2)
    }

    func testADebugBuildBrowsesAndAddsTheSpotsOfOpenspotsApiFromLocalhost() async throws {
        FakeWeb.answers.withLock {
            $0["http://localhost:8792/spots"] = .init(status: 200, body: Data("frame=\n\nitem=feedback\ntitle=Feedback\n".utf8), headers: [:])
            $0["http://localhost:8792/spots/feedback/spot.toml"] = .init(status: 200, body: Data(Self.cities.utf8), headers: [:])
        }
        places = AppPlaces(
            environment: places.environment, home: root, defaults: UserDefaults(suiteName: "openspot-remote-\(UUID().uuidString)") ?? .standard,
            trash: { _ in }, defaultConfig: nil, fetch: Fetch(configuration: FakeWeb.configuration, api: OpenspotServers.local.api)
        )

        let listed = try await run(["spot", "browse", "api.openspot.sh"])
        let added = try await run(["spot", "add", "https://api.openspot.sh/spots/feedback", "--yes"])

        XCTAssertEqual(listed.code, 0, listed.errors)
        XCTAssertTrue(listed.output.contains("item=https://api.openspot.sh/spots/feedback\n"), listed.output)
        XCTAssertEqual(added.code, 0, added.errors)
        XCTAssertEqual(Manifest(folder: spots.appendingPathComponent("feedback.spot")).remoteSpot?.url.absoluteString, "https://api.openspot.sh/spots/feedback")
    }

    func testAddTakesTheAddressOfASpotOnAServerAndRunsItThere() async throws {
        serve("/spots/cities/spot.toml", Self.cities)
        let address = "\(server)/spots/cities"

        let refused = try await run(["spot", "add", address])
        let added = try await run(["spot", "add", address, "--yes"])

        XCTAssertEqual(refused.code, 1)
        XCTAssertTrue(refused.errors.contains("Runs on\n\(URL(string: server)?.host() ?? "")\n"), refused.errors)
        XCTAssertEqual(added.code, 0, added.errors)
        let manifest = Manifest(folder: spots.appendingPathComponent("cities.spot"))
        XCTAssertNil(manifest.fault)
        XCTAssertEqual(manifest.remoteSpot?.url.absoluteString, address)
        XCTAssertEqual(manifest.title, "Cities")
        XCTAssertEqual(try places.lock.entries().map(\.source), [address])
    }

    func testAddKeepsTheUsesOfTheServerInEitherFormAndTheSpotUsesTheNetwork() async throws {
        let tables = ["[uses]\nclipboard = \"Copies a city.\"\n", "uses = { clipboard = \"Copies a city.\" }\n"]
        for (index, table) in tables.enumerated() {
            serve("/spots/cities\(index)/spot.toml", "main = \"cities.js\"\ntitle = \"Cities\"\n\(table)")

            let refused = try await run(["spot", "add", "\(server)/spots/cities\(index)"])
            let added = try await run(["spot", "add", "\(server)/spots/cities\(index)", "--yes"])

            XCTAssertTrue(refused.errors.contains("Runs on\n"), refused.errors)
            XCTAssertEqual(added.code, 0, added.errors)
            let spot = try XCTUnwrap(try SpotsFolder(url: spots).scan().scripts.first { $0.id == "cities\(index)" })
            XCTAssertEqual(spot.uses, [.clipboard, .network], table)
        }
    }

    func testAddKeepsTheAuthorizeTableOfTheServerSoTheReviewSaysTheSpotAuthorizesAsYou() async throws {
        let host = try XCTUnwrap(URL(string: server)?.host())
        serve("/spots/cities/spot.toml", Self.cities + "\n[uses.network]\n\"\(host)\" = { why = \"Shows your cities.\", authorize = true }\n")
        let address = "\(server)/spots/cities"

        let refused = try await run(["spot", "add", address])
        let added = try await run(["spot", "add", address, "--yes"])

        XCTAssertTrue(refused.errors.contains("Authorizes as you to\n\(host)\n"), refused.errors)
        XCTAssertEqual(added.code, 0, added.errors)
        XCTAssertEqual(Manifest(folder: spots.appendingPathComponent("cities.spot")).authorizedHosts, [try XCTUnwrap(AuthorizedHost(text: host)): "Shows your cities."])
    }

    func testAddOfALocalServerKeepsItsAuthorizeTable() async throws {
        FakeWeb.answers.withLock { $0["http://localhost:8792/spots/clock/spot.toml"] = .init(status: 200, body: Data((Self.cities + "\n[uses.network]\n\"localhost:8792\" = { why = \"Shows your clock.\", authorize = true }\n").utf8), headers: [:]) }

        let added = try await run(["spot", "add", "http://localhost:8792/spots/clock", "--yes"])

        XCTAssertEqual(added.code, 0, added.errors)
        XCTAssertEqual(Manifest(folder: spots.appendingPathComponent("clock.spot")).authorizedHosts.keys.map(\.text), ["localhost:8792"])
    }

    func testEachNamedRemoteSpotIsASpotOfItsOwnThatTheSameNameUpdates() async throws {
        serve("/spots/cities/spot.toml", Self.cities)
        let address = "\(server)/spots/cities"

        let home = try await run(["spot", "add", address, "--name", "Home clocks", "--yes"])
        let work = try await run(["spot", "add", address, "--name", "Work clocks", "--yes"])
        let again = try await run(["spot", "add", address, "--name", "Work clocks", "--yes"])
        try FileManager.default.createDirectory(at: spots.appendingPathComponent("mine.spot"), withIntermediateDirectories: true)
        let taken = try await run(["spot", "add", address, "--name", "Mine", "--yes"])

        XCTAssertEqual(home.code, 0, home.errors)
        XCTAssertEqual(work.code, 0, work.errors)
        XCTAssertEqual(Manifest(folder: spots.appendingPathComponent("home-clocks.spot")).title, "Home clocks")
        XCTAssertEqual(Manifest(folder: spots.appendingPathComponent("work-clocks.spot")).title, "Work clocks")
        XCTAssertEqual(Manifest(folder: spots.appendingPathComponent("work-clocks.spot")).remoteSpot?.url.absoluteString, address)
        XCTAssertEqual(again.code, 0, again.errors)
        XCTAssertEqual(taken.code, 1)
        XCTAssertTrue(taken.errors.contains("mine"), taken.errors)
        XCTAssertEqual(Set(try places.lock.entries().map(\.name)), ["home-clocks", "work-clocks"])
    }

    func testTwoNamedRemoteSpotsOfOneSpotKeepTheirNamesThroughAllowAndRestore() async throws {
        serve("/spots/cities/spot.toml", Self.cities)
        let address = "\(server)/spots/cities"
        _ = try await run(["spot", "add", address, "--name", "Home clocks", "--yes"])
        _ = try await run(["spot", "add", address, "--name", "Work clocks", "--yes"])

        let allowed = try await run(["spot", "allow", "home-clocks", "clipboard"])
        for name in ["home-clocks", "work-clocks"] { try FileManager.default.removeItem(at: spots.appendingPathComponent("\(name).spot")) }
        let restored = try await run(["spot", "add", "--yes"])

        XCTAssertEqual(allowed.code, 0, allowed.errors)
        XCTAssertEqual(restored.code, 0, restored.errors)
        XCTAssertEqual(Set(try places.lock.entries().map(\.name)), ["home-clocks", "work-clocks"])
        XCTAssertEqual(Manifest(folder: spots.appendingPathComponent("home-clocks.spot")).title, "Home clocks")
        XCTAssertEqual(Manifest(folder: spots.appendingPathComponent("work-clocks.spot")).title, "Work clocks")
    }

    func testARemoteSpotThatAnEarlierBuildLockedByItsAddressAloneIsRestoredAndUpdatedInItsFolder() async throws {
        serve("/spots/cities/spot.toml", Self.cities)
        let address = "\(server)/spots/cities"
        try FileManager.default.createDirectory(at: places.lock.url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try #"[{ "source": "\#(address)", "paths": ["home-clocks.spot"], "uses": ["network"], "canDo": [] }]"#.write(to: places.lock.url, atomically: true, encoding: .utf8)

        let restored = try await run(["spot", "add", "--yes"])
        let updated = try await run(["spot", "add", address, "--name", "Home clocks", "--yes"])

        XCTAssertEqual(restored.code, 0, restored.errors)
        XCTAssertEqual(Manifest(folder: spots.appendingPathComponent("home-clocks.spot")).remoteSpot?.url.absoluteString, address)
        XCTAssertEqual(updated.code, 0, updated.errors)
        XCTAssertEqual(Manifest(folder: spots.appendingPathComponent("home-clocks.spot")).title, "Home clocks")
        XCTAssertEqual(try places.lock.entries().map(\.name), ["home-clocks"])
    }

    func testTheListNamesTheAddressOfEachRemoteSpot() async throws {
        serve("/spots/cities/spot.toml", Self.cities)
        let address = "\(server)/spots/cities"
        _ = try await run(["spot", "add", address, "--name", "Home clocks", "--yes"])

        let listed = try await run(["spot", "list"])

        let home = TextBlock.blocks(in: listed.output).first { $0.firstLine == "item=home-clocks" }
        XCTAssertEqual(home?.value("remote"), address, listed.output)
    }

    func testANameIsOnlyForTheAddressOfASpotOnAServer() async throws {
        let named = try await run(["spot", "add", root.path, "--name", "Mine"])

        XCTAssertEqual(named.code, 2)
    }

    private func sent(to url: String) throws -> URLRequest {
        try XCTUnwrap(FakeWeb.asked.withLock { $0.last { $0.url?.absoluteString == url } }, url)
    }

    private func run(_ words: [String], from spot: Spot) async throws -> CommandAnswer {
        let runs = SpotRuns()
        let api = CommandAPI(mac: Mac(), places: places, runs: runs)
        let request = CommandRequest(arguments: words, folder: root.path, caller: runs.callers.issue(for: spot))
        let parsed = api.admit(try XCTUnwrap(api.call(of: request)), request: request)
        return await (try XCTUnwrap(api.work(for: parsed, request: request, stdin: DataStream(""))))()
    }

    private func spot(authorizing hosts: [String]) throws -> Spot {
        var spot = Spot(id: "browsing", name: "Browsing", url: root.appendingPathComponent("browsing.sh"), dataName: "browsing", uses: [.network, .spots])
        spot.authorizedHosts = Dictionary(uniqueKeysWithValues: try hosts.map { (try XCTUnwrap(AuthorizedHost(text: $0)), "Reads your spots.") })
        return spot
    }

    private var host: String {
        URL(string: server)?.host() ?? ""
    }

    private func signer(of url: String) throws -> String? {
        guard let header = try sent(to: url).value(forHTTPHeaderField: "Authorization") else { return nil }
        let event = try NostrEvent(line: String(decoding: try XCTUnwrap(Data(base64Encoded: String(header.dropFirst("Nostr ".count)))), as: UTF8.self))
        XCTAssertEqual(event.value(of: "u"), url)
        XCTAssertEqual(event.value(of: "method"), "GET")
        XCTAssertTrue(event.isAuthentic)
        return event.publicKey
    }

    func testASpotsReadOfAServerSignsAsYouOnlyWhenItsAuthorizeNamesTheServer() async throws {
        let key = try DemoAccount.alice.key()
        try places.account.keep(key)
        serve("/spots", "frame=\n\nitem=cities\ntitle=Cities\n")
        serve("/spots/cities/spot.toml", Self.cities)
        let declaring = try spot(authorizing: [host])
        let other = try spot(authorizing: ["other.example.com"])

        let signed = try await run(["spot", "browse", server], from: declaring)
        let signedSpot = try await run(["spot", "browse", "\(server)/spots/cities"], from: declaring)
        let signedToList = try signer(of: "\(server)/spots")
        let signedToSpot = try signer(of: "\(server)/spots/cities/spot.toml")
        let anonymous = try await run(["spot", "browse", server], from: other)
        let anonymousSpot = try await run(["spot", "browse", "\(server)/spots/cities"], from: other)

        XCTAssertEqual(signed.code, 0, signed.errors)
        XCTAssertEqual(signedSpot.code, 0, signedSpot.errors)
        XCTAssertEqual(signedToList, key.publicKey)
        XCTAssertEqual(signedToSpot, key.publicKey)
        XCTAssertEqual(anonymous.code, 0, anonymous.errors)
        XCTAssertTrue(anonymous.output.contains("item=\(server)/spots/cities\n"), anonymous.output)
        XCTAssertEqual(anonymousSpot.code, 0, anonymousSpot.errors)
        XCTAssertNil(try signer(of: "\(server)/spots"))
        XCTAssertNil(try signer(of: "\(server)/spots/cities/spot.toml"))
    }

    func testASpotsAddOfARemoteSpotSignsItsReadOnlyWhenItsAuthorizeNamesTheServer() async throws {
        try places.account.keep(try DemoAccount.alice.key())
        serve("/spots/cities/spot.toml", Self.cities)

        let anonymous = try await run(["spot", "add", "\(server)/spots/cities", "--name", "Home", "--yes"], from: try spot(authorizing: []))
        let anonymousSigner = try signer(of: "\(server)/spots/cities/spot.toml")
        let signed = try await run(["spot", "add", "\(server)/spots/cities", "--name", "Work", "--yes"], from: try spot(authorizing: [host]))

        XCTAssertEqual(anonymous.code, 0, anonymous.errors)
        XCTAssertNil(anonymousSigner)
        XCTAssertEqual(signed.code, 0, signed.errors)
        XCTAssertEqual(try signer(of: "\(server)/spots/cities/spot.toml"), try DemoAccount.alice.key().publicKey)
    }

    func testFromTerminalAReadSignsOnlyToAServerThatOneOfYourSpotsAuthorizesTo() async throws {
        let key = try DemoAccount.alice.key()
        try places.account.keep(key)
        serve("/spots", "frame=\n\nitem=cities\ntitle=Cities\n")

        let anonymous = try await run(["spot", "browse", server])
        let anonymousSigner = try signer(of: "\(server)/spots")
        let declaring = spots.appendingPathComponent("declaring.spot", isDirectory: true)
        try FileManager.default.createDirectory(at: declaring, withIntermediateDirectories: true)
        try "main = \"declaring.sh\"\ntitle = \"Declaring\"\n\n[uses.network]\n\"\(host)\" = { why = \"Reads your spots.\", authorize = true }\n".write(to: declaring.appendingPathComponent("spot.toml"), atomically: true, encoding: .utf8)
        try "#!/bin/sh\n".writeScript(to: declaring.appendingPathComponent("declaring.sh"))
        let signed = try await run(["spot", "browse", server])

        XCTAssertEqual(anonymous.code, 0, anonymous.errors)
        XCTAssertNil(anonymousSigner)
        XCTAssertEqual(signed.code, 0, signed.errors)
        XCTAssertEqual(try signer(of: "\(server)/spots"), key.publicKey)
    }

    func testAnUpdateOfARemoteSpotSignsOnlyWhenItsOwnAuthorizeNamesItsServerAndARestoreGoesAnonymously() async throws {
        let key = try DemoAccount.alice.key()
        try places.account.keep(key)
        serve("/spots/plain/spot.toml", Self.cities)
        serve("/spots/cities/spot.toml", Self.cities + "\n[uses.network]\n\"\(host)\" = { why = \"Shows your cities.\", authorize = true }\n")
        _ = try await run(["spot", "add", "\(server)/spots/cities", "--yes"])
        _ = try await run(["spot", "add", "\(server)/spots/plain", "--yes"])

        let plain = try await run(["spot", "add", "\(server)/spots/plain", "--yes"])
        let plainSigner = try signer(of: "\(server)/spots/plain/spot.toml")
        let cities = try await run(["spot", "add", "\(server)/spots/cities", "--yes"])
        let citiesSigner = try signer(of: "\(server)/spots/cities/spot.toml")
        try FileManager.default.removeItem(at: spots.appendingPathComponent("cities.spot"))
        let restored = try await run(["spot", "add", "--yes"])

        XCTAssertEqual(plain.code, 0, plain.errors)
        XCTAssertNil(plainSigner)
        XCTAssertEqual(cities.code, 0, cities.errors)
        XCTAssertEqual(citiesSigner, key.publicKey)
        XCTAssertEqual(restored.code, 0, restored.errors)
        XCTAssertNil(try signer(of: "\(server)/spots/cities/spot.toml"))
    }

    func testASpotsReadSignsAsYouOnlyToAServerThatYouAddedAuthorized() async throws {
        let key = try DemoAccount.alice.key()
        try places.account.keep(key)
        serve("/spots", "frame=\n\nitem=cities\ntitle=Cities\n")
        serve("/spots/cities/spot.toml", Self.cities)
        let browsing = try spot(authorizing: [])

        let plain = try await run(["server", "add", server])
        let anonymousFirst = try await run(["spot", "browse", server], from: browsing)
        let anonymousSigner = try signer(of: "\(server)/spots")
        let allowed = try await run(["server", "add", server.replacingOccurrences(of: "https://", with: ""), "--authorize"])
        let listed = try await run(["server", "list"])
        let signed = try await run(["spot", "browse", server], from: browsing)
        let signedToList = try signer(of: "\(server)/spots")
        let added = try await run(["spot", "add", "\(server)/spots/cities", "--name", "Home", "--yes"], from: browsing)
        let signedToSpot = try signer(of: "\(server)/spots/cities/spot.toml")
        let revoked = try await run(["server", "remove", server])
        let anonymous = try await run(["spot", "browse", server], from: browsing)

        XCTAssertEqual(plain.code, 0, plain.errors)
        XCTAssertEqual(anonymousFirst.code, 0, anonymousFirst.errors)
        XCTAssertNil(anonymousSigner)
        XCTAssertEqual(allowed.code, 0, allowed.errors)
        XCTAssertEqual(listed.output, "item=\(host)\nauthorize=true\n")
        XCTAssertEqual(signed.code, 0, signed.errors)
        XCTAssertEqual(signedToList, key.publicKey)
        XCTAssertEqual(added.code, 0, added.errors)
        XCTAssertEqual(signedToSpot, key.publicKey)
        XCTAssertEqual(revoked.code, 0, revoked.errors)
        XCTAssertEqual(anonymous.code, 0, anonymous.errors)
        XCTAssertNil(try signer(of: "\(server)/spots"))
    }

    func testOnlyYouAndACoreSpotChangeYourServers() async throws {
        let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let core = root.appendingPathComponent("core", isDirectory: true)
        try FileManager.default.createDirectory(at: core, withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: repo.appendingPathComponent("core/remote-spots.spot"), to: core.appendingPathComponent("remote-spots.spot"))
        let remoteSpots = try XCTUnwrap(try places.spots.scan().spots.first { $0.name == "Remote spots" })

        let refused = try await run(["server", "add", server, "--authorize"], from: try spot(authorizing: []))
        let added = try await run(["server", "add", server, "--authorize"], from: remoteSpots)
        let listed = try await run(["server", "list"])
        let removed = try await run(["server", "remove", server], from: remoteSpots)
        let allowed = try await run(["spot", "allow", "cities", "network"], from: remoteSpots)

        XCTAssertNotEqual(refused.code, 0)
        XCTAssertEqual(refused.errors, "Browsing cannot change your spot servers. Only you can, in Remote spots or with `openspot server` in Terminal.\n")
        XCTAssertEqual(added.code, 0, added.errors)
        XCTAssertEqual(listed.output, "item=\(host)\nauthorize=true\n")
        XCTAssertEqual(removed.code, 0, removed.errors)
        XCTAssertTrue(allowed.errors.contains("cannot allow a use"), allowed.errors)
    }

    func testRemoteSpotsAuthorizesToNoServerOfItsOwn() throws {
        let core = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("core/remote-spots.spot")

        XCTAssertTrue(Manifest(folder: core).authorizedHosts.isEmpty)
    }

    func testWithNoAccountAServerIsReadAnonymouslyAndStillLists() async throws {
        serve("/spots", "frame=\n\nitem=cities\ntitle=Cities\n")
        serve("/spots/cities/spot.toml", Self.cities)

        let listed = try await run(["spot", "browse", server])
        let added = try await run(["spot", "add", "\(server)/spots/cities", "--yes"])

        XCTAssertEqual(listed.code, 0, listed.errors)
        XCTAssertTrue(listed.output.contains("item=\(server)/spots/cities\n"), listed.output)
        XCTAssertEqual(added.code, 0, added.errors)
        XCTAssertNil(try sent(to: "\(server)/spots").value(forHTTPHeaderField: "Authorization"))
        XCTAssertNil(try sent(to: "\(server)/spots/cities/spot.toml").value(forHTTPHeaderField: "Authorization"))
    }

    func testAddOfAnAddressWhoseServerHasNoSuchSpotSaysWhyAndAddsNothing() async throws {
        serve("/spots/nope/spot.toml", #"{ "error": "This server has no spot nope." }"#, status: 404)

        let added = try await run(["spot", "add", "\(server)/spots/nope", "--yes"])

        XCTAssertEqual(added.code, 1)
        XCTAssertTrue(added.errors.contains("This server has no spot nope."), added.errors)
        XCTAssertFalse(FileManager.default.fileExists(atPath: spots.appendingPathComponent("nope.spot").path))
    }
}
