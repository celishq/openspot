import XCTest
@testable import OpenspotCore

final class AlertSenderTests: PanelCase {
    private let api = "https://\(UUID().uuidString.lowercased()).example.com"

    override func places() -> AppPlaces {
        let servers = OpenspotServers(store: OpenspotServers.local.store, registry: OpenspotServers.local.registry, api: api)
        return AppPlaces(environment: environment, home: folder, defaults: defaults, trash: trash, defaultConfig: defaultConfig, disk: configDisk, fetch: Fetch(configuration: FakeWeb.configuration, wait: 30, servers: servers), network: storeNetwork)
    }

    override func setUp() async throws {
        try await super.setUp()
        try model.files.account.keep(try DemoAccount.alice.key())
    }

    private func serve(_ path: String, _ status: Int = 200, body: String = "") {
        FakeWeb.answers.withLock { $0[api + path] = .init(status: status, body: Data(body.utf8), headers: [:]) }
    }

    private func asked(_ path: String) -> [URLRequest] {
        FakeWeb.asked.withLock { $0.filter { $0.url?.absoluteString == api + path } }
    }

    private func body(of request: URLRequest) -> String {
        guard let stream = request.httpBodyStream else { return String(decoding: request.httpBody ?? Data(), as: UTF8.self) }
        stream.open()
        defer { stream.close() }
        var bytes = Data()
        var chunk = [UInt8](repeating: 0, count: 4096)
        while case let count = stream.read(&chunk, maxLength: chunk.count), count > 0 { bytes.append(contentsOf: chunk.prefix(count)) }
        return String(decoding: bytes, as: UTF8.self)
    }

    private func run(_ words: [String]) async throws -> CommandAnswer {
        let api = CommandAPI(mac: Mac(), places: model.files, app: ModelApp(model: model), runs: model.runs)
        return await (try XCTUnwrap(api.work(for: CommandRequest(arguments: ["alert", "sender"] + words, folder: folder.path))))()
    }

    func testAddPostsTheNameSignedAsTheAccountAndPrintsTheTokenWithTheAddressThatTakesAlerts() async throws {
        serve("/alerts/senders", body: "token=abc.def\n")

        let added = try await run(["add", "CI"])

        XCTAssertEqual(added.code, 0, added.errors)
        XCTAssertEqual(added.output, "token=abc.def\nurl=\(api)/alerts/abc.def\n")
        let request = try XCTUnwrap(asked("/alerts/senders").last)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(body(of: request), "name=CI\n")
        XCTAssertTrue(request.value(forHTTPHeaderField: "Authorization")?.hasPrefix("Nostr ") == true)
    }

    func testListPrintsEachSenderOfTheServer() async throws {
        serve("/alerts/senders", body: "item=CI\nmade=2026-12-20T10:00:00Z\nused=2026-12-20T11:00:00Z\nnotify=true\n\nitem=Home server\nmade=2026-12-19T10:00:00Z\nnotify=false\n")

        let listed = try await run(["list"])

        XCTAssertEqual(listed.code, 0, listed.errors)
        let blocks = TextBlock.blocks(in: listed.output)
        XCTAssertEqual(blocks.map { $0.fields.first?.value }, ["CI", "Home server"])
        XCTAssertEqual(blocks[0].value("used"), "2026-12-20T11:00:00Z")
        XCTAssertEqual(blocks[0].value("notify"), "true")
        XCTAssertNil(blocks[1].value("used"))
        XCTAssertEqual(blocks[1].value("notify"), "false")
        XCTAssertEqual(asked("/alerts/senders").last?.httpMethod, "GET")
    }

    func testRemoveDeletesTheSenderByItsName() async throws {
        serve("/alerts/senders/Home%20server")
        serve("/alerts/senders", body: "")

        let removed = try await run(["remove", "Home server"])

        XCTAssertEqual(removed.code, 0, removed.errors)
        XCTAssertEqual(asked("/alerts/senders/Home%20server").last?.httpMethod, "DELETE")
    }

    func testNotifyTurnsTheSwitchOfASender() async throws {
        serve("/alerts/senders/CI")

        let turned = try await run(["notify", "CI", "off"])

        XCTAssertEqual(turned.code, 0, turned.errors)
        let request = try XCTUnwrap(asked("/alerts/senders/CI").last)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(body(of: request), "notify=false\n")
    }

    func testARefusalOfTheServerSaysItsReason() async throws {
        serve("/alerts/senders", 409, body: #"{ "error": "A sender is already named CI." }"#)

        let added = try await run(["add", "CI"])

        XCTAssertEqual(added.code, 1)
        XCTAssertEqual(added.errors, "A sender is already named CI.\n")
    }

    func testWithNoAccountNothingIsAsked() async throws {
        try model.files.account.remove()

        let listed = try await run(["list"])

        XCTAssertEqual(listed.code, 1)
        XCTAssertTrue(listed.errors.contains("account"), listed.errors)
        XCTAssertTrue(asked("/alerts/senders").isEmpty)
    }
}
