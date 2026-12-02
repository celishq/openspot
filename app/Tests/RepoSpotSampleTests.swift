import XCTest
@testable import OpenspotCore

final class RepoSpotSampleTests: XCTestCase {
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

    func testEachStoreSpotThatDrawsInThePanelShowsASample() throws {
        let outside = ["browser-tab.spot", "color-picker.spot", "grid.spot", "pen.spot"]
        let spots = StoreSource(url: Repo.root.appendingPathComponent("store")).spots().compactMap(\.spots.first)
        let bare = spots.filter { SpotSamples.read(of: $0).forms.isEmpty }.map { $0.url.deletingLastPathComponent().lastPathComponent }.filter { !outside.contains($0) }

        XCTAssertFalse(spots.isEmpty)
        XCTAssertEqual(bare.sorted(), [], "Save what each prints over made-up data into samples/1-<what it shows>.frame.")
    }
}
