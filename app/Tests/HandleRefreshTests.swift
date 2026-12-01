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
            environment: ["OPENSPOT_CONFIG": root.appendingPathComponent("config").path, "OPENSPOT_SPOTS": root.appendingPathComponent("spots").path, "OPENSPOT_HANDLES": "https://handles.test"],
            home: root, defaults: UserDefaults(suiteName: "openspot-handles-\(UUID().uuidString)") ?? .standard, defaultConfig: nil,
            fetch: Fetch(configuration: FakeWeb.configuration)
        )
    }

    private func asked() -> [String] {
        FakeWeb.asked.withLock { $0.compactMap { $0.url?.absoluteString } }
    }

    func testReadingAnAuthorAsksTheIndexNothing() {
        _ = places.readAuthor(account: "a1", handle: "kolom")

        XCTAssertEqual(asked(), [])
    }

    func testAStorePageThatShowsAnAuthorAsksTheIndexForItsHandle() async throws {
        let file = root.appendingPathComponent("Cups.spot")
        let cups = try SpotPackage(files: [
            .init(path: "cups.spot/cups.sh", isExecutable: true, contents: Data("#!/bin/sh\n".utf8)),
            .init(path: "cups.spot/spot.toml", isExecutable: false, contents: Data("title = 'Cups'".utf8))
        ]).proven()
        try cups.zip(to: file)
        let account = try XCTUnwrap(cups.proof).owner.id
        FakeWeb.answers.withLock { $0["https://handles.test/ids/\(account)"] = .init(status: 200, body: Data("{\"handle\":\"tester\"}".utf8), headers: [:]) }
        let store = Store(places: places)

        _ = await store.show(file: file)

        try await wait("the handle of the author") { self.places.knownHandles.read(account) == "tester" }
        XCTAssertEqual(asked(), ["https://handles.test/ids/\(account)"])
    }
}
