import XCTest
@testable import OpenspotCore

@MainActor
final class PortalTests: XCTestCase {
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
            defaults: UserDefaults(suiteName: "openspot-portal-\(UUID().uuidString)") ?? .standard,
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

    func testListPrintsEachSpotOfTheServerWithTheCommandThatAddsIt() async throws {
        serve("/spots", "frame=\n\nitem=cities\ntitle=Cities\ndetail=The time around the world\nicon=globe\n")

        let listed = try await run(["spot", "browse", server])

        XCTAssertEqual(listed.code, 0, listed.errors)
        XCTAssertEqual(listed.output, "frame=\n\nitem=cities\ntitle=Cities\ndetail=The time around the world\nicon=globe\naction=spot add \(server)/spots/cities\n")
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

    func testAddTakesTheAddressOfASpotOnAServerAndRunsItThere() async throws {
        serve("/spots/cities/spot.toml", Self.cities)
        let address = "\(server)/spots/cities"

        let refused = try await run(["spot", "add", address])
        let added = try await run(["spot", "add", address, "--yes"])

        XCTAssertEqual(refused.code, 1)
        XCTAssertTrue(refused.errors.contains("Runs on\n\(URL(string: server)?.host() ?? "")\n"), refused.errors)
        XCTAssertEqual(added.code, 0, added.errors)
        let manifest = Manifest(folder: spots.appendingPathComponent("cities.spot"))
        XCTAssertNil(manifest.failure)
        XCTAssertEqual(manifest.address?.url.absoluteString, address)
        XCTAssertEqual(manifest.title, "Cities")
        XCTAssertTrue(manifest.uses.contains("network"), "\(manifest.uses)")
        XCTAssertEqual(try places.lock.entries().map(\.source), [address])
    }

    func testAddOfAnAddressWhoseServerHasNoSuchSpotSaysWhyAndAddsNothing() async throws {
        serve("/spots/nope/spot.toml", #"{ "error": "This server has no spot nope." }"#, status: 404)

        let added = try await run(["spot", "add", "\(server)/spots/nope", "--yes"])

        XCTAssertEqual(added.code, 1)
        XCTAssertTrue(added.errors.contains("This server has no spot nope."), added.errors)
        XCTAssertFalse(FileManager.default.fileExists(atPath: spots.appendingPathComponent("nope.spot").path))
    }
}
