import XCTest
@testable import OpenspotCore

final class ThemeWordsTests: XCTestCase {
    func testAThemeIsTheOneWordForHowOpenspotLooks() throws {
        let files = FileManager.default
        let docs = try files.subpathsOfDirectory(atPath: Repo.root.appendingPathComponent("docs").path).filter { $0.hasSuffix(".md") }.map { "docs/\($0)" }
        let old = try Regex(#"\b(skins?(?! tone)|card looks?|skin\.toml|look\.toml)\b"#).ignoresCase()

        let named = try (docs + ["GLOSSARY.md", "MANUAL.md", "SPOTS.md", "TRUST.md", "AGENTS.md"]).filter { name in
            try String(contentsOf: Repo.root.appendingPathComponent(name), encoding: .utf8).contains(old)
        }

        XCTAssertEqual(named, [])
    }

    func testOnlyTheThemeOfTheConfigSaysHowOpenspotLooks() throws {
        let config = ConfigFile(url: try temporaryFolder().appendingPathComponent("config.toml"))
        try config.change { $0.set(theme: "Mine") }

        XCTAssertEqual(try String(contentsOf: config.url, encoding: .utf8), "theme = \"Mine\"\n")
        XCTAssertFalse(CommandNoun.all.contains { $0.name == "skin" || $0.name == "look" })
    }
}
