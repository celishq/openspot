import XCTest
@testable import OpenspotCore

final class JunkSpotTests: RepoSpotsCase {
    private func cache(_ folder: URL, _ path: String, megabytes: Int) throws -> URL {
        let url = folder.appendingPathComponent(path)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        try Data(count: megabytes * 1024 * 1024).write(to: url.appendingPathComponent("blob"))
        return url
    }

    private func withJunk(_ body: (URL, Spot) async throws -> Void) async throws {
        let junk = try spot(named: "Junk")
        try await withPrivateHome { folder in
            let f = folder.path
            try """
            #!/bin/sh
            case "$1 $2" in
              'cache get') cat '\(f)/cache-'"$3" 2>/dev/null ;;
              'cache set') cat > '\(f)/cache-'"$3" ;;
              'route '*) printf '%s\\n' "$*" >> '\(f)/routes' ;;
              'notify '*) shift; [ "$1" = --icon ] && shift 2; printf '%s\\n' "$*" >> '\(f)/toasts' ;;
            esac
            """.writeScript(to: folder.appendingPathComponent("tools/openspot"))
            let npm = try cache(folder, "home/.npm/_cacache", megabytes: 3)
            let brew = try cache(folder, "home/Library/Caches/Homebrew", megabytes: 2)
            try await TestSettings.with(["files": "\(npm.path)\n\(brew.path)", "trash": "false", "smallest": "1 MB", "keep_days": "7"]) {
                try await body(folder, junk)
            }
        }
    }

    func testEachMeasuredCacheIsTickedAndOneButtonNamesWhatGoes() async throws {
        try await withJunk { _, junk in
            try await junk.perform("rescan", timeout: 60)
            let sheet = try await junk.items(timeout: 60)

            XCTAssertEqual(sheet.items.map(\.run), ["npm", "homebrew"])
            XCTAssertEqual(sheet.items.map(\.isOn), [true, true])
            XCTAssertEqual(sheet.items.map(\.openTitle), ["Keep", "Keep"])
            let remove = try XCTUnwrap(sheet.part("remove"))
            XCTAssertEqual(remove.title, "Delete 2 · 5 MB")
            XCTAssertEqual(remove.key, ActionKey(name: "return", isCommand: true))
            XCTAssertEqual(sheet.part("keep")?.title, "Keep all")
            XCTAssertFalse(sheet.actions.contains { $0.id == "all" })
        }
    }

    func testAKeptCacheStaysWhenTheTickedOnesGo() async throws {
        try await withJunk { folder, junk in
            try await junk.perform("rescan", timeout: 60)
            try await junk.perform("press", input: "input.openspot.item=npm\n", timeout: 60)
            let kept = try await junk.items(timeout: 60)

            XCTAssertEqual(kept.items.map(\.isOn), [false, true])
            XCTAssertEqual(kept.items.map(\.openTitle), ["Delete", "Keep"])
            XCTAssertEqual(kept.part("remove")?.title, "Delete 1 · 2 MB")

            try await junk.perform("remove", timeout: 60)

            XCTAssertTrue(FileManager.default.fileExists(atPath: folder.appendingPathComponent("home/.npm/_cacache/blob").path))
            XCTAssertFalse(FileManager.default.fileExists(atPath: folder.appendingPathComponent("home/Library/Caches/Homebrew/blob").path))
            XCTAssertEqual(self.toasts(in: folder), ["Freed 2 MB."])
        }
    }

    func testWithNothingTickedNoButtonMovesAnything() async throws {
        try await withJunk { _, junk in
            try await junk.perform("rescan", timeout: 60)
            try await junk.perform("press", input: "input.openspot.item=npm\n", timeout: 60)
            try await junk.perform("press", input: "input.openspot.item=homebrew\n", timeout: 60)
            let sheet = try await junk.items(timeout: 60)

            XCTAssertEqual(sheet.items.map(\.isOn), [false, false])
            XCTAssertNil(sheet.part("remove"))
            XCTAssertNotNil(sheet.part("keep"))
        }
    }

    func testKeepAllClosesTheSheetAndRemovesNothing() async throws {
        try await withJunk { folder, junk in
            try await junk.perform("rescan", timeout: 60)
            try await junk.perform("keep", timeout: 60)

            XCTAssertEqual(try self.read("routes", in: folder), "route close\n")
            XCTAssertTrue(FileManager.default.fileExists(atPath: folder.appendingPathComponent("home/.npm/_cacache/blob").path))
            XCTAssertTrue(FileManager.default.fileExists(atPath: folder.appendingPathComponent("home/Library/Caches/Homebrew/blob").path))
        }
    }
}
