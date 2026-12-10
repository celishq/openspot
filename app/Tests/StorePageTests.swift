import XCTest
@testable import OpenspotCore

final class StorePageTests: XCTestCase {
    private var folders: [URL] {
        let root = Repo.root
        return ["store", "examples"].map { root.appendingPathComponent($0) }
    }

    func testEachExampleHasAReadme() throws {
        let spots = try folders.flatMap { try FileManager.default.contentsOfDirectory(at: $0, includingPropertiesForKeys: nil) }.filter { $0.pathExtension == "spot" }
        let missing = spots.filter { !FileManager.default.fileExists(atPath: $0.appendingPathComponent("readme.md").path) }.map(\.lastPathComponent)

        XCTAssertFalse(spots.isEmpty)
        XCTAssertEqual(missing.sorted(), [])
    }

    func testEachSpotFolderListsInAStore() throws {
        let unlisted = try folders.flatMap { folder in
            let listed = Set(StoreSource(url: folder).spots().map(\.id))
            return try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
                .filter { $0.pathExtension == "spot" && !listed.contains($0.deletingPathExtension().lastPathComponent) }.map(\.lastPathComponent)
        }

        XCTAssertEqual(unlisted, [], "Name the main script of each such spot after its folder.")
    }

    func testNoSpotKeepsASampleOutsideItsSamplesFolder() throws {
        let root = Repo.root
        let spots = try Repo.spotFolders.flatMap { try FileManager.default.contentsOfDirectory(at: root.appendingPathComponent($0), includingPropertiesForKeys: nil) }.filter { $0.pathExtension == "spot" }
        let stray = spots.flatMap { spot in ["sample.sh", "sample.frame"].map { spot.appendingPathComponent($0) } }
            .filter { FileManager.default.fileExists(atPath: $0.path) }.map { $0.path.replacingOccurrences(of: root.path + "/", with: "") }

        XCTAssertFalse(spots.isEmpty)
        XCTAssertEqual(stray, [], "Move each into samples/ as a .frame, named by its order and what it shows.")
    }

    func testEachStoreSpotThatDrawsInThePanelShowsTwoToFourSamples() throws {
        let spots = StoreSource(url: Repo.root.appendingPathComponent("store")).spots().compactMap(\.spots.first)
        let off = spots.filter { ($0.showsState || $0.showsInSheet) && !(2...4).contains(SpotSamples.read(of: $0).all.count) }.map { $0.url.deletingLastPathComponent().lastPathComponent }

        XCTAssertFalse(spots.isEmpty)
        XCTAssertEqual(off.sorted(), [], "Save its card, its main act and an empty or edge state, over made-up data, into samples/<order>-<what it shows>.frame.")
    }

    func testEachStoreReadmeLeadsWithOneSentenceListsItsTasksAndEndsOnWhatItSends() throws {
        let store = Repo.root.appendingPathComponent("store")
        let readmes = try FileManager.default.contentsOfDirectory(at: store, includingPropertiesForKeys: nil).filter { $0.pathExtension == "spot" }
            .map { ($0.deletingPathExtension().lastPathComponent, try String(contentsOf: $0.appendingPathComponent("readme.md"), encoding: .utf8)) }
        let off = readmes.filter { _, text in
            let paragraphs = text.components(separatedBy: "\n\n").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
            guard let lead = paragraphs.first, let last = paragraphs.last else { return true }
            let words = text.split(whereSeparator: \.isWhitespace).count
            let leadIsOneSentence = !lead.contains("\n") && !lead.hasPrefix("-") && !lead.hasPrefix("#") && lead.hasSuffix(".") && !lead.dropLast().contains(". ")
            return words > 150 || !leadIsOneSentence || !text.contains("\n- **") || !last.contains("network") || text.contains("\n#") || text.contains("**Settings:**")
        }.map(\.0)

        XCTAssertFalse(readmes.isEmpty)
        XCTAssertEqual(off.sorted(), [], "Follow the form of a store readme in core/AGENTS.md.")
    }
}
