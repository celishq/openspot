import XCTest
@testable import OpenspotCore

@MainActor
final class SiteReachTests: XCTestCase {
    private var folder: URL!

    override func setUp() async throws {
        folder = try temporaryFolder()
    }

    private func spot(_ toml: String, script: String = "") throws -> Spot {
        try "#!/bin/sh\n\(script)\n".writeScript(to: folder.spotFile("rates"), toml: "title = 'Rates'\n\(toml)")
        return try XCTUnwrap(SpotFile(file: folder.spotFile("rates"), id: "rates")?.spots.first)
    }

    func testAFetchFollowsARedirectOnlyToASiteTheSpotNames() async throws {
        RedirectingWeb.forget()
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [RedirectingWeb.self]
        let sites = "[uses.network]\n\"img.example.com\" = \"Reads.\"\n\"cdn.example.com\" = \"Reads.\"\n"
        let env = SpotEnv(spot: try spot(sites), cache: SpotCache(folder: folder), fetch: Fetch(configuration: configuration))

        let near = await env.fetch("https://img.example.com/near.png", method: "GET", headers: [:], body: nil)
        let far = await env.fetch("https://img.example.com/far.png", method: "GET", headers: [:], body: nil)

        guard case .answered(200, _, _, let body) = near else { return XCTFail("\(near)") }
        XCTAssertEqual(body, "png")
        guard case .answered(302, _, _, _) = far else { return XCTFail("\(far)") }
        XCTAssertEqual(RedirectingWeb.hosts(), ["img.example.com", "cdn.example.com", "img.example.com"])
    }

    func testTheCheckNamesALinkThatASpotWithNamedSitesCannotOpen() async throws {
        let sites = "files = ['~/Documents']\n[uses.network]\n\"api.example.com\" = \"Reads.\"\n"
        _ = try spot(sites, script: "exit 0\ncurl -s https://api.example.com\nopen \"https://example.com\"")
        let limited = await SpotCheck(folder: SpotsFolder(url: folder)).findings().map(\.fault).filter { $0.contains("sandbox") }
        XCTAssertEqual(limited, ["Rates calls open with a link, which its sandbox refuses. Add open to its uses, or make no such call."])

        _ = try spot("uses = { network = '' }", script: "exit 0\nopen \"$url\"")
        let wide = await SpotCheck(folder: SpotsFolder(url: folder)).findings().map(\.fault).filter { $0.contains("sandbox") }
        XCTAssertEqual(wide, [])
    }
}
