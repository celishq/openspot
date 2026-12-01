import XCTest
@testable import OpenspotCore

final class ReadmeTests: XCTestCase {
    private var folder: URL!

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("openspot-listing-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: folder)
    }

    func testEachCoreSpotHasAReadme() throws {
        let spots = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../spots").standardizedFileURL
        let choices = SpotsFolder(url: folder, core: spots).coreChoices()

        XCTAssertFalse(choices.isEmpty)
        for spot in choices {
            XCTAssertTrue(FileManager.default.fileExists(atPath: Readme.url(beside: spot.url).path), "\(spot.name) has no readme")
        }
    }

    func testEachLinkOfAShippedReadmeReachesAWebPageOrAFileBesideIt() throws {
        let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../..").standardizedFileURL
        let readmes = try ["spots", "store", "examples"].flatMap { place in
            try FileManager.default.contentsOfDirectory(at: repo.appendingPathComponent(place), includingPropertiesForKeys: nil)
                .map { $0.appendingPathComponent(Readme.name) }
                .filter { FileManager.default.fileExists(atPath: $0.path) }
        }
        XCTAssertFalse(readmes.isEmpty)
        for readme in readmes {
            let text = try String(contentsOf: readme, encoding: .utf8)
            for match in text.matches(of: /\]\(([^)\s]+)\)/) {
                let target = String(match.1)
                guard !WebPictures.isWeb(target), !target.hasPrefix("mailto:") else { continue }
                let file = readme.deletingLastPathComponent().appendingPathComponent(String(target.prefix { $0 != "#" })).standardizedFileURL
                XCTAssertTrue(file.path.hasPrefix(readme.deletingLastPathComponent().path) && FileManager.default.fileExists(atPath: file.path), "\(readme.deletingLastPathComponent().lastPathComponent) links to \(target), which a spot does not ship")
            }
        }
    }

    func testTheLinesNameEachPictureOrVideoInTheFolderByItsFullPath() throws {
        let readme = folder.appendingPathComponent("timer.spot/readme.md")
        try FileManager.default.createDirectory(at: readme.deletingLastPathComponent(), withIntermediateDirectories: true)
        try "# Timer\n\n![The sheet](shot.png)\n![](/tmp/a.mov)\n![Web](https://example.com/a.jpg)\n".write(to: readme, atomically: true, encoding: .utf8)
        let folder = readme.deletingLastPathComponent().path

        XCTAssertEqual(Readme(Readme.read(at: readme), in: readme.deletingLastPathComponent()).lines, ["# Timer", "", "![The sheet](\(folder)/shot.png)", "![](/tmp/a.mov)", "![Web](https://example.com/a.jpg)"])
    }

    func testTheReviewShowsAPictureOrVideoByItsCaptionOrItsFileName() {
        XCTAssertEqual(Readme.review("# Timer\n![The sheet](shot.png)\n![](demo.mov)\nCounts down."), "# Timer\n[The sheet]\n[demo.mov]\nCounts down.")
    }
}
