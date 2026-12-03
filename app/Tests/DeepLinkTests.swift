import XCTest
@testable import OpenspotCore

final class DeepLinkTests: XCTestCase {
    private func words(_ text: String) -> [String]? {
        URL(string: text).flatMap(DeepLink.init(url:))?.words
    }

    func testALinkOfEitherBuildIsTheWordsOfAnOpenCommand() {
        XCTAssertEqual(words("openspot://store"), ["store", "open"])
        XCTAssertEqual(words("openspot://store/ports"), ["store", "open", "ports"])
        XCTAssertEqual(words("openspot://store?search=dark%20mode"), ["store", "open", "--search", "dark mode"])
        XCTAssertEqual(words("openspot-nightly://spot/caffeinate"), ["spot", "open", "caffeinate"])
        XCTAssertEqual(words("openspot://install?from=https%3A%2F%2Fexample.com%2Fclock.spot"), ["store", "open", "--file", "https://example.com/clock.spot"])
    }

    func testEachBuildRegistersASchemeThatTheLinkReads() throws {
        let project = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("project.yml")
        let text = try String(contentsOf: project, encoding: .utf8)
        let schemes = text.split(separator: "\n").compactMap { line -> String? in
            let parts = line.split(separator: ":", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
            return parts.count == 2 && parts[0] == "OPENSPOT_URL_SCHEME" ? parts[1] : nil
        }
        XCTAssertEqual(Set(schemes), DeepLink.schemes)
        XCTAssertTrue(text.contains("- $(OPENSPOT_URL_SCHEME)"))
    }

    func testALinkNeverNamesAVerbButOpen() {
        let links = [
            "openspot://spot/remove", "openspot://store/--yes", "openspot://spot/caffeinate?query=x", "openspot://store?search=--file",
            "openspot://install?from=%2Ftmp%2Fclock.spot", "openspot://store/get/ports", "openspot://app/quit"
        ]
        for link in links {
            guard let words = words(link) else { continue }
            XCTAssertEqual(words[1], "open", link)
            XCTAssertFalse(words.dropFirst(2).contains { $0.hasPrefix("-") && !["--search", "--file"].contains($0) }, link)
            XCTAssertTrue(words.count < 4 || ["--search", "--file"].contains(words[2]), link)
        }
    }

    func testRefusesALinkItDoesNotKnow() {
        XCTAssertNil(words("https://openspot.sh/spot/ports"))
        XCTAssertNil(words("openspot://spot"))
        XCTAssertNil(words("openspot://spot/a/b"))
        XCTAssertNil(words("openspot://delete/ports"))
        XCTAssertNil(words("openspot://store/..%2Fhome"))
        XCTAssertNil(words("openspot://store/--yes"))
        XCTAssertNil(words("openspot://install"))
        XCTAssertNil(words("openspot://install?from=https%3A%2F%2Fexample.com%2Fnotes.txt"))
        XCTAssertNil(words("openspot://install?from=%2Ftmp%2Fclock.spot"))
    }

    func testFollowingALinkRunsItsCommand() async throws {
        let app = FakeRunningApp()
        let root = try temporaryFolder()
        let api = CommandAPI(mac: Mac(), places: .test(["OPENSPOT_CONFIG": root.appendingPathComponent("config").path, "OPENSPOT_SPOTS": root.appendingPathComponent("spots").path]), app: app)

        let spot = try await XCTUnwrap(URL(string: "openspot://spot/caffeinate").flatMap(DeepLink.init(url:))).follow(in: api, folder: root.path)
        let install = try await XCTUnwrap(URL(string: "openspot://install?from=https%3A%2F%2Fexample.com%2Fclock.spot").flatMap(DeepLink.init(url:))).follow(in: api, folder: root.path)

        XCTAssertEqual(spot.code, 0, spot.errors)
        XCTAssertEqual(install.code, 0, install.errors)
        let opened = await app.opened
        XCTAssertEqual(opened, ["open caffeinate", "store source https://example.com/clock.spot"])
    }
}
