import XCTest
@testable import OpenspotCore

final class AppsSpotTests: RepoSpotsCase {
    private func apps() throws -> Spot {
        try XCTUnwrap(try scan.spots.first { $0.name == "Apps" })
    }

    static func fakeApp(in folder: URL, running: Bool) throws -> URL {
        let app = folder.appendingPathComponent("Applications/Zed.app")
        let contents = app.appendingPathComponent("Contents")
        try FileManager.default.createDirectory(at: contents.appendingPathComponent("MacOS"), withIntermediateDirectories: true)
        try """
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
        <plist version="1.0"><dict><key>CFBundleIdentifier</key><string>dev.zed.Zed</string></dict></plist>
        """.write(to: contents.appendingPathComponent("Info.plist"), atomically: true, encoding: .utf8)
        let tools = folder.appendingPathComponent("tools")
        try "#!/bin/sh\nprintf '%s\\n' '\(app.path)' /System/Applications/Notes.app\n".writeScript(to: tools.appendingPathComponent("find"))
        let live = running ? "\(app.path)/Contents/MacOS/zed" : "/usr/sbin/cfprefsd"
        try "#!/bin/sh\nprintf '%s\\n' '\(live)' /usr/libexec/logd\n".writeScript(to: tools.appendingPathComponent("ps"))
        try "#!/bin/sh\nprintf '%s\\n' \"$@\" >> '\(folder.path)/osascript-args'\n".writeScript(to: tools.appendingPathComponent("osascript"))
        for tool in ["launchctl", "defaults"] {
            try "#!/bin/sh\necho \"$*\" >> '\(folder.path)/\(tool)-args'\n".writeScript(to: tools.appendingPathComponent(tool))
        }
        return app
    }

    func testARunningAppShowsADotAndOffersQuitAndASystemAppCannotBeDeleted() async throws {
        let apps = try apps()
        try await withPrivateHome { folder in
            let app = try Self.fakeApp(in: folder, running: true)

            let lines = try await apps.items(timeout: 60)

            let zed = try XCTUnwrap(lines.items.first { $0.run == app.path })
            let notes = try XCTUnwrap(lines.items.first { $0.title == "Notes" })
            XCTAssertEqual(lines.errors, [])
            XCTAssertTrue(zed.isOn)
            XCTAssertNil(zed.hides)
            XCTAssertEqual(notes.hides, ["quit", "uninstall"])
            XCTAssertEqual(apps.taking(lines).frameActions(for: zed).map(\.id), ["reveal", "quit", "uninstall"])
        }
    }

    func testAPressOfAnAppOpensIt() async throws {
        let apps = try apps()
        try await withPrivateHome { folder in
            try await apps.handle(SpotItem(title: "Notes", run: "/System/Applications/Notes.app"), timeout: 60)

            XCTAssertEqual(try self.read("opened", in: folder), "/System/Applications/Notes.app\n")
        }
    }

    func testQuitAsksTheAppToQuitByItsBundleId() async throws {
        let apps = try apps()
        try await withPrivateHome { folder in
            let app = try Self.fakeApp(in: folder, running: true)

            try await apps.handle("quit", [app.path], timeout: 60)

            let said = try String(contentsOf: folder.appendingPathComponent("osascript-args"), encoding: .utf8)
            XCTAssertEqual(said, "-e\ntell application id \"dev.zed.Zed\" to quit\n")
        }
    }

    func testAFailedQuitNamesItsCause() async throws {
        let apps = try apps()
        try await withPrivateHome { folder in
            let app = try Self.fakeApp(in: folder, running: true)
            let causes: [(String, String, String?)] = [
                ("Zed got an error: Not authorized to send Apple events to Zed. (-1743)", "Openspot cannot quit Zed. Allow Openspot to control it in Privacy & Security, then try again.", "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation"),
                ("User canceled. (-128)", "Zed stayed open, since it cancelled the quit.", nil),
                ("Zed got an error: A privilege violation occurred. (-10004)", "Zed did not quit: Zed got an error: A privilege violation occurred.", nil)
            ]
            for (said, message, link) in causes {
                try "#!/bin/sh\necho '0:30: execution error: \(said)' >&2\nexit 1\n".writeScript(to: folder.appendingPathComponent("tools/osascript"))
                do {
                    try await apps.handle("quit", [app.path], timeout: 60)
                    XCTFail("A failed quit did not fail")
                } catch SpotError.failed(_, let failure, let help) {
                    XCTAssertEqual(failure, message)
                    XCTAssertEqual(help?.absoluteString, link)
                }
            }
        }
    }

    func testAReadFindsTheAppsAgainOnlyWhenAFolderOfAppsChanged() async throws {
        let apps = try apps()
        try await withPrivateHome { folder in
            let app = try Self.fakeApp(in: folder, running: false)
            let scans = folder.appendingPathComponent("scans").path
            let changed = folder.appendingPathComponent("changed").path
            try """
            #!/bin/sh
            case " $* " in
              *' -newer '*) cat '\(changed)' 2>/dev/null ;;
              *) echo scan >> '\(scans)'; printf '%s\\n' "$(cat '\(folder.path)/found' 2>/dev/null || echo '\(app.path)')" ;;
            esac

            """.writeScript(to: folder.appendingPathComponent("tools/find"))

            _ = try await apps.items(timeout: 60)
            let kept = try await apps.items(timeout: 60)
            try "/Applications/Alfa.app".write(toFile: folder.appendingPathComponent("found").path, atomically: true, encoding: .utf8)
            let stillKept = try await apps.items(timeout: 60)
            try "/Applications".write(toFile: changed, atomically: true, encoding: .utf8)
            let found = try await apps.items(timeout: 60)

            XCTAssertEqual(kept.items.map(\.title), ["Finder", "Zed"])
            XCTAssertEqual(stillKept.items.map(\.title), ["Finder", "Zed"])
            XCTAssertEqual(found.items.map(\.title), ["Alfa", "Finder"])
            XCTAssertEqual(try self.read("scans", in: folder), "scan\nscan\n")
        }
    }

    func testAReadWithKeptAppsStartsNoSortAndNoRm() async throws {
        let apps = try apps()
        try await withPrivateHome { folder in
            let app = try Self.fakeApp(in: folder, running: true)
            try """
            #!/bin/sh
            case " $* " in
              *' -newer '*) ;;
              *) printf '%s\\n' '\(app.path)' /System/Applications/Notes.app ;;
            esac

            """.writeScript(to: folder.appendingPathComponent("tools/find"))
            _ = try await apps.items(timeout: 60)
            for tool in ["sort", "rm"] {
                try "#!/bin/sh\necho \(tool) >> '\(folder.path)/started'\nexec /usr/bin/\(tool) \"$@\"\n".writeScript(to: folder.appendingPathComponent("tools/\(tool)"))
            }

            let lines = try await apps.items(timeout: 60)

            XCTAssertEqual(lines.items.map(\.title), ["Finder", "Notes", "Zed"])
            XCTAssertEqual(lines.items.filter(\.isOn).map(\.title), ["Zed"])
            XCTAssertFalse(FileManager.default.fileExists(atPath: folder.appendingPathComponent("started").path))
        }
    }
}
