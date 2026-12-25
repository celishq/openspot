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

    private func holding(_ junk: Spot, _ work: () async throws -> Void) async throws {
        let lock = open(ScriptProcess.dataFolder(base: TestEnvironment.values, dataName: junk.dataName).appendingPathComponent("work.lock").path, O_RDWR | O_CREAT | O_CLOEXEC, 0o644)
        XCTAssertGreaterThanOrEqual(lock, 0)
        XCTAssertEqual(flock(lock, LOCK_EX), 0)
        defer { close(lock) }
        try await work()
    }

    func testTheProgressOfAWorkThatWasKilledDoesNotShow() async throws {
        try await withJunk { folder, junk in
            try await junk.perform("rescan", timeout: 60)
            try "removing\tnpm\t1\t2\tblob\n".write(to: folder.appendingPathComponent("cache-state"), atomically: true, encoding: .utf8)

            let left = try await junk.items(timeout: 60)
            var held: Frame?
            try await holding(junk) { held = try await junk.items(timeout: 60) }

            XCTAssertEqual(left.items.first?.subtitle?.hasPrefix("3 MB · "), true, left.items.first?.subtitle ?? "")
            XCTAssertEqual(held?.items.first?.subtitle, "Removing 1 of 2 · blob")
        }
    }

    func testTheLockOfAScanThatWasKilledStopsNoScan() async throws {
        try await withJunk { _, junk in
            try FileManager.default.createDirectory(at: ScriptProcess.dataFolder(base: TestEnvironment.values, dataName: junk.dataName).appendingPathComponent("scan.lock"), withIntermediateDirectories: true)

            try await junk.perform("rescan", timeout: 60)

            let sheet = try await junk.items(timeout: 60)
            XCTAssertEqual(sheet.items.map(\.run), ["npm", "homebrew"])
        }
    }

    func testARemovalWaitsForTheScanThatRuns() async throws {
        try await withJunk { folder, junk in
            let f = folder.path
            try await junk.perform("rescan", timeout: 60)
            try """
            #!/bin/sh
            [ ! -f '\(f)/removing' ] || exec /usr/bin/du "$@"
            touch '\(f)/measuring'
            n=0
            while [ ! -f '\(f)/removing' ] && [ $n -lt 100 ]; do sleep 0.02; n=$((n + 1)); done
            [ ! -f '\(f)/removing' ] || touch '\(f)/overlap'
            exec /usr/bin/du "$@"
            """.writeScript(to: folder.appendingPathComponent("tools/du"))
            try "#!/bin/sh\ncase \"$*\" in *_cacache*) touch '\(f)/removing' ;; esac\nexec /bin/rm \"$@\"\n".writeScript(to: folder.appendingPathComponent("tools/rm"))

            async let scan: Void = junk.perform("rescan", timeout: 60)
            try await wait("the scan measures") { FileManager.default.fileExists(atPath: "\(f)/measuring") }
            async let removal: Void = junk.perform("remove", timeout: 60)
            _ = try await (scan, removal)

            XCTAssertFalse(FileManager.default.fileExists(atPath: "\(f)/overlap"))
            XCTAssertFalse(FileManager.default.fileExists(atPath: folder.appendingPathComponent("home/.npm/_cacache/blob").path))
            XCTAssertEqual(self.toasts(in: folder), ["Freed 5 MB."])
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
