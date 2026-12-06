import XCTest
@testable import OpenspotCore

@MainActor
final class HandleRefreshTests: XCTestCase {
    private var root: URL!
    private var places: AppPlaces!

    override func setUp() async throws {
        FakeWeb.answers.withLock { $0 = [:] }
        FakeWeb.asked.withLock { $0 = [] }
        root = try temporaryFolder()
        places = AppPlaces(
            environment: ["OPENSPOT_CONFIG": root.appendingPathComponent("config").path, "OPENSPOT_SPOTS": root.appendingPathComponent("spots").path, "OPENSPOT_REGISTRIES": "handles.test"],
            home: root, defaults: UserDefaults(suiteName: "openspot-handles-\(UUID().uuidString)") ?? .standard, defaultConfig: nil,
            fetch: Fetch(configuration: FakeWeb.configuration)
        )
    }

    private func asked() -> [String] {
        FakeWeb.asked.withLock { $0.compactMap { $0.url?.absoluteString } }
    }

    func testReadingAnAuthorAsksTheRegistryNothing() {
        _ = places.readAuthor(account: "a1", handle: "kolom")

        XCTAssertEqual(asked(), [])
    }

    func testAStorePageThatShowsAnAuthorAsksItsRegistryForItsHandle() async throws {
        let file = root.appendingPathComponent("Cups.spot")
        let cups = try SpotPackage(naming: [
            .init(path: "cups.spot/cups.sh", isExecutable: true, contents: Data("#!/bin/sh\n".utf8)),
            .init(path: "cups.spot/spot.toml", isExecutable: false, contents: Data("title = 'Cups'".utf8))
        ]).proven()
        try cups.zip(to: file)
        let owner = try XCTUnwrap(cups.proof).owner
        let account = owner.id
        let entry = "{\"names\":{\"tester\":\"\(owner.current)\"},\"accounts\":{\"tester\":[\(owner.events.map(\.line).joined(separator: ","))]}}"
        let url = "https://handles.test/.well-known/nostr.json?name=tester"
        FakeWeb.answers.withLock { $0[url] = .init(status: 200, body: Data(entry.utf8), headers: [:]) }
        let store = Store(places: places)

        _ = await store.show(source: file.path)

        try await wait("the handle of the author") { self.places.knownHandles.read(account) == "tester@handles.test" }
        XCTAssertEqual(asked(), [url])
    }
}
