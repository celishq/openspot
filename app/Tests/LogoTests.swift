import XCTest
@testable import OpenspotCore

final class LogoTests: XCTestCase {
    private func name(_ link: String) throws -> String? {
        Logo(of: try XCTUnwrap(URL(string: link)))?.name
    }

    func testALinkFindsTheLogoOfItsService() throws {
        let links = [
            "https://github.com/a/b": "github",
            "https://gist.github.com/a": "github",
            "https://www.youtube.com/watch?v=1": "youtube",
            "https://docs.google.com/document/d/1/edit": "google-docs",
            "https://docs.google.com/spreadsheets/d/1": "google-sheets",
            "https://docs.google.com/presentation/d/1": "google-slides",
            "https://docs.google.com/forms/d/1": "google-forms",
            "https://search.google.com/search-console?resource_id=a": "google-search-console",
            "https://MAIL.google.com/mail/u/0": "gmail",
            "https://maps.google.com": "google-maps",
            "https://www.google.com/maps/place/a": "google-maps",
            "https://www.google.com/search?q=a": "google",
            "https://earth.google.com": "google",
            "https://team.atlassian.net/wiki/a": "confluence",
            "https://teams.microsoft.com/l/a": "microsoft-teams",
            "https://music.youtube.com/watch?v=1": "youtube",
            "https://www.x.com/a": "x",
            "https://team.slack.com/archives/1": "slack",
            "https://team.atlassian.net/browse/AB-1": "jira"
        ]
        for (link, logo) in links { XCTAssertEqual(try name(link), logo, link) }
    }

    func testALinkOfAnotherSiteFindsNone() throws {
        for link in ["https://example.com", "https://notgithub.com", "https://github.com.example.com", "https://team.atlassian.net/admin", "https://docs.example.com/spreadsheets", "https://netflix.com.example.com"] {
            XCTAssertNil(try name(link), link)
        }
    }

    func testEachLogoHasOnePictureAndEachPictureHasALogo() throws {
        let files = try FileManager.default.contentsOfDirectory(atPath: Repo.root.appendingPathComponent("app/Logos").path)

        XCTAssertEqual(files.filter { $0.hasSuffix(".png") }.sorted(), Logo.all.map { "\($0.name).png" }.sorted())
    }

    func testTheDocsNameEachLogoAndItsSites() throws {
        let page = try String(contentsOf: Repo.root.appendingPathComponent("docs/reference/logos.md"), encoding: .utf8)
        let rows = page.split(separator: "\n").filter { $0.hasPrefix("| `logo:") }.map(String.init)

        XCTAssertEqual(rows, Logo.all.map { logo in "| `\(logo.text)` | \(logo.title) | \(logo.sites.map { "`\($0)`" }.joined(separator: ", ")) |" }, "run make logos")
    }

    func testAnIconNamesALogo() throws {
        let logo = try XCTUnwrap(Logo(name: "github"))

        XCTAssertEqual(Icon(text: "logo:github"), .logo(logo))
        XCTAssertEqual(Icon(text: "logo:github")?.text, "logo:github")
        XCTAssertEqual(Icon(text: "logo:github")?.isPicture, true)
        XCTAssertNil(Icon(text: "logo:nobody"))
        XCTAssertEqual(SpotItem(title: "a", run: "a", picture: .logo(logo)).cardIcon, .logo(logo))
    }
}
