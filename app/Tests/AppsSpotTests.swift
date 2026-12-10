import XCTest
@testable import OpenspotCore

final class AppsSpotTests: RepoSpotsCase {
    private func apps() throws -> Spot {
        try XCTUnwrap(try scan.spots.first { $0.name == "Apps" })
    }

    private static func fakeApp(in folder: URL, running: Bool) throws -> URL {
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

    private static func library(_ folder: URL, _ path: String) throws -> URL {
        let url = folder.appendingPathComponent("Library").appendingPathComponent(path)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data().write(to: url)
        return url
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

    private static func plist(_ pairs: [String: String], at url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let body = pairs.sorted { $0.key < $1.key }.map { "<key>\($0.key)</key><string>\($0.value)</string>" }.joined()
        try "<?xml version=\"1.0\" encoding=\"UTF-8\"?><plist version=\"1.0\"><dict>\(body)</dict></plist>".write(to: url, atomically: true, encoding: .utf8)
    }

    private static func fullApp(in folder: URL) throws -> URL {
        let app = try fakeApp(in: folder, running: false)
        try plist(["CFBundleIdentifier": "dev.zed.Zed", "CFBundleExecutable": "zed"], at: app.appendingPathComponent("Contents/Info.plist"))
        try plist(["CFBundleIdentifier": "dev.zed.Zed.Share"], at: app.appendingPathComponent("Contents/PlugIns/Share.appex/Contents/Info.plist"))
        let helpers = app.appendingPathComponent("Contents/Library/LaunchServices")
        try FileManager.default.createDirectory(at: helpers, withIntermediateDirectories: true)
        try Data().write(to: helpers.appendingPathComponent("dev.zed.Zed.helper"))
        try """
        #!/bin/sh
        case "$*" in
          *Share.appex*) exit 1 ;;
          *'--entitlements'*) printf '%s' '<?xml version="1.0" encoding="UTF-8"?><plist version="1.0"><dict><key>com.apple.security.application-groups</key><array><string>TEAM.dev.zed</string></array></dict></plist>' ;;
        esac

        """.writeScript(to: folder.appendingPathComponent("tools/codesign"))
        try """
        #!/bin/sh
        case "$1" in
          --file-info) [ "$2" = '\(app.path)' ] && printf 'volume: /\npath: x\n\npkgid: dev.zed.pkg\n' ;;
          --pkg-info) printf 'package-id: dev.zed.pkg\nvolume: \(folder.path)/\nlocation: \n' ;;
          --only-files) printf '%s\n' Applications/Zed.app/Contents/Info.plist usr/local/bin/zed usr/local/bin/gone ;;
        esac

        """.writeScript(to: folder.appendingPathComponent("tools/pkgutil"))
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("usr/local/bin"), withIntermediateDirectories: true)
        try Data(count: 3000).write(to: folder.appendingPathComponent("usr/local/bin/zed"))
        return app
    }

    func testUninstallFindsEveryFileOfTheAppAndItsPartsAndShowsThemByKindWithTheirSize() async throws {
        let apps = try apps()
        try await withPrivateHome { folder in
            let app = try Self.fullApp(in: folder)
            let share = try Self.library(folder, "Containers/dev.zed.Zed.Share/Data/x").deletingLastPathComponent().deletingLastPathComponent()
            let scripts = try Self.library(folder, "Application Scripts/dev.zed.Zed/x").deletingLastPathComponent()
            let group = try Self.library(folder, "Group Containers/TEAM.dev.zed/x").deletingLastPathComponent()
            let cache = try Self.library(folder, "Caches/dev.zed.Zed/db").deletingLastPathComponent()
            try Data(count: 2_000_000).write(to: cache.appendingPathComponent("db"))
            let preferences = try Self.library(folder, "Preferences/dev.zed.Zed.plist")
            let agent = try Self.library(folder, "LaunchAgents/dev.zed.Zed.helper.plist")
            let crash = try Self.library(folder, "Logs/DiagnosticReports/zed-2026-01-01-000000.ips")
            let support = try Self.library(folder, "Application Support/Zed/settings.json").deletingLastPathComponent()
            let dot = folder.appendingPathComponent(".config/zed")
            try FileManager.default.createDirectory(at: dot, withIntermediateDirectories: true)
            let other = try Self.library(folder, "LaunchAgents/dev.zed.Zedx.plist")
            _ = try Self.library(folder, "Caches/com.other.App/db")
            let page = "uninstall:\(app.path)"

            try await apps.handle("uninstall", [app.path], timeout: 60)
            let sheet = try await apps.items(page: page, timeout: 60)

            XCTAssertEqual(try self.read("routes", in: folder), "route push \(page) --title Uninstall Zed\n")
            XCTAssertEqual(sheet.root?.value("detail"), "Move the app and its files to the Trash. Files found only by the app's name wait for your tick.")
            XCTAssertEqual(sheet.items.map(\.run), ["app", "data", "caches", "settings", "helpers", "logs", "named", "installer"])
            XCTAssertEqual(sheet.items.map(\.title), ["Zed", "Data", "Caches", "Settings", "Background items", "Logs", "Found by name", "Installer files"])
            XCTAssertEqual(sheet.items.map(\.isOn), [true, true, true, true, true, true, false, false])
            XCTAssertEqual(sheet.items.map(\.openTitle), ["Keep", "Keep", "Keep", "Keep", "Keep", "Keep", "Move to Trash", "Move to Trash"])
            XCTAssertEqual(sheet.items.first { $0.run == "caches" }?.subtitle, "1 MB · ~/Library/Caches")
            XCTAssertEqual(sheet.items.first { $0.run == "data" }?.subtitle?.hasSuffix(" · 3 items"), true)
            XCTAssertEqual(sheet.items.first { $0.run == "installer" }?.subtitle, "4 KB · ~/usr/local/bin")
            XCTAssertEqual(sheet.part("remove")?.key, ActionKey(name: "return", isCommand: true))
            XCTAssertEqual(sheet.part("remove")?.title?.hasPrefix("Move 6 to Trash · "), true)
            XCTAssertEqual(sheet.part("keep")?.title, "Keep Zed")
            XCTAssertEqual(sheet.pick, .stay)

            try await apps.perform("press", input: "input.openspot.item=data\n", page: page, timeout: 60)
            try await apps.perform("press", input: "input.openspot.item=named\n", page: page, timeout: 60)
            let turned = try await apps.items(page: page, timeout: 60)
            XCTAssertEqual(turned.items.map(\.isOn), [true, false, true, true, true, true, true, false])
            XCTAssertEqual(turned.part("remove")?.title?.hasPrefix("Move 6 to Trash · "), true)
            try await apps.perform("remove", page: page, timeout: 60)

            let said = try String(contentsOf: folder.appendingPathComponent("osascript-args"), encoding: .utf8)
            for gone in [app, cache, preferences, agent, crash, support, dot] {
                XCTAssertTrue(said.contains(gone.path + "\n"), gone.path)
            }
            for kept in [share, scripts, group, other, folder.appendingPathComponent("usr/local/bin/zed")] {
                XCTAssertFalse(said.contains(kept.path + "\n"), kept.path)
            }
            XCTAssertEqual(self.toasts(in: folder), ["Moved Zed and 6 of its files to the Trash"])
            XCTAssertEqual(try self.read("routes", in: folder), "route push \(page) --title Uninstall Zed\nroute back\n")
        }
    }

    func testRemoveWithNothingTickedMovesNothingAndWithTheAppUntickedCountsOnlyItsFiles() async throws {
        let apps = try apps()
        try await withPrivateHome { folder in
            let app = try Self.fakeApp(in: folder, running: false)
            let cache = try Self.library(folder, "Caches/dev.zed.Zed/db").deletingLastPathComponent()
            let page = "uninstall:\(app.path)"
            let said = folder.appendingPathComponent("osascript-args")

            try await apps.perform("press", input: "input.openspot.item=app\n", page: page, timeout: 60)
            try await apps.perform("press", input: "input.openspot.item=caches\n", page: page, timeout: 60)
            let none = try await apps.items(page: page, timeout: 60)
            XCTAssertEqual(none.items.map(\.run), ["app", "caches"])
            XCTAssertNil(none.part("remove"))
            XCTAssertNotNil(none.part("keep"))
            do {
                try await apps.perform("remove", page: page, timeout: 60)
                XCTFail("A move of nothing did not fail")
            } catch SpotError.failed(_, let failure, _) {
                XCTAssertEqual(failure, "Nothing is ticked, so Zed and its files stay where they are. Tick what goes to the Trash, then try again.")
            }
            XCTAssertFalse(FileManager.default.fileExists(atPath: said.path))

            try await apps.perform("press", input: "input.openspot.item=caches\n", page: page, timeout: 60)
            try await apps.perform("remove", page: page, timeout: 60)

            let moved = try String(contentsOf: said, encoding: .utf8)
            XCTAssertTrue(moved.contains(cache.path + "\n"))
            XCTAssertFalse(moved.contains(app.path + "\n"))
            XCTAssertEqual(self.toasts(in: folder), ["Moved 1 file of Zed to the Trash"])
        }
    }

    func testRemovingOnlyTheFilesOfARunningAppQuitsItStopsItsBackgroundItemsAndClearsItsSettings() async throws {
        let apps = try apps()
        try await withPrivateHome { folder in
            let app = try Self.fakeApp(in: folder, running: true)
            let said = folder.appendingPathComponent("osascript-args")
            try "#!/bin/sh\nif [ -f '\(said.path)' ]; then echo /usr/sbin/cfprefsd; else echo '\(app.path)/Contents/MacOS/zed'; fi\n".writeScript(to: folder.appendingPathComponent("tools/ps"))
            let preferences = try Self.library(folder, "Preferences/dev.zed.Zed.plist")
            let agent = folder.appendingPathComponent("Library/LaunchAgents/dev.zed.Zed.helper.plist")
            try Self.plist(["Label": "dev.zed.Zed.agent"], at: agent)
            let page = "uninstall:\(app.path)"

            try await apps.perform("press", input: "input.openspot.item=app\n", page: page, timeout: 60)
            try await apps.perform("remove", page: page, timeout: 60)

            let moved = try String(contentsOf: said, encoding: .utf8)
            XCTAssertTrue(moved.hasPrefix("-e\ntell application id \"dev.zed.Zed\" to quit\n"))
            XCTAssertTrue(moved.contains(preferences.path + "\n"))
            XCTAssertTrue(moved.contains(agent.path + "\n"))
            XCTAssertFalse(moved.contains(app.path + "\n"))
            XCTAssertEqual(try self.read("launchctl-args", in: folder), "bootout gui/\(getuid())/dev.zed.Zed.agent\n")
            XCTAssertEqual(try self.read("defaults-args", in: folder), "delete dev.zed.Zed\n")
            XCTAssertEqual(self.toasts(in: folder), ["Moved 2 files of Zed to the Trash"])
        }
    }

    func testKeepGoesBackAndMovesNothing() async throws {
        let apps = try apps()
        try await withPrivateHome { folder in
            let app = try Self.fakeApp(in: folder, running: false)

            try await apps.perform("keep", page: "uninstall:\(app.path)", timeout: 60)

            XCTAssertEqual(try self.read("routes", in: folder), "route back\n")
            XCTAssertFalse(FileManager.default.fileExists(atPath: folder.appendingPathComponent("osascript-args").path))
        }
    }

    func testAFailedMoveToTheTrashNamesItsCause() async throws {
        let apps = try apps()
        try await withPrivateHome { folder in
            let app = try Self.fakeApp(in: folder, running: false)
            let page = "uninstall:\(app.path)"
            let causes: [(String, String, String?)] = [
                ("User canceled. (-128)", "You cancelled, so Zed stays where it is.", nil),
                ("Finder got an error: Not authorized to send Apple events to Finder. (-1743)", "Openspot cannot move Zed to the Trash. Allow Openspot to control Finder in Privacy & Security, then try again.", "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation"),
                ("Finder got an error: The operation can’t be completed because the disk is locked. (-1425)", "Finder did not move Zed to the Trash: Finder got an error: The operation can’t be completed because the disk is locked.", nil)
            ]
            for (finder, message, link) in causes {
                try "#!/bin/sh\necho '0:120: execution error: \(finder)' >&2\nexit 1\n".writeScript(to: folder.appendingPathComponent("tools/osascript"))
                do {
                    try await apps.perform("remove", page: page, timeout: 60)
                    XCTFail("A failed move did not fail")
                } catch SpotError.failed(_, let said, let help) {
                    XCTAssertEqual(said, message)
                    XCTAssertEqual(help?.absoluteString, link)
                }
            }
            try FileManager.default.removeItem(at: app)
            do {
                try await apps.perform("remove", page: page, timeout: 60)
                XCTFail("A move of a gone app did not fail")
            } catch SpotError.failed(_, let said, _) {
                XCTAssertEqual(said, "Zed is no longer in \(app.deletingLastPathComponent().path), so there is nothing to move to the Trash.")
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

    func testAnAppThatLinksIntoTheSystemIsPartOfMacOSAndCannotBeUninstalled() async throws {
        let apps = try apps()
        try await withPrivateHome { folder in
            _ = try Self.fakeApp(in: folder, running: false)
            let safari = folder.appendingPathComponent("Applications/Safari.app")
            try FileManager.default.createSymbolicLink(atPath: safari.path, withDestinationPath: "/System/Applications/Notes.app")
            try "#!/bin/sh\nprintf '%s\\n' '\(safari.path)'\n".writeScript(to: folder.appendingPathComponent("tools/find"))

            let lines = try await apps.items(timeout: 60)

            XCTAssertEqual(lines.items.first { $0.title == "Safari" }?.hides, ["quit", "uninstall"])
            do {
                try await apps.handle("uninstall", [safari.path], timeout: 60)
                XCTFail("An app of macOS was taken for deletion")
            } catch SpotError.failed(_, let message, _) {
                XCTAssertEqual(message, "Safari is part of macOS, so it cannot be uninstalled.")
            }
            XCTAssertFalse(FileManager.default.fileExists(atPath: folder.appendingPathComponent("routes").path))
        }
    }

    func testASystemAppIsNeverDeleted() async throws {
        let apps = try apps()
        try await withPrivateHome { folder in
            _ = try Self.fakeApp(in: folder, running: false)

            do {
                try await apps.handle("uninstall", ["/System/Applications/Notes.app"], timeout: 60)
                XCTFail("A system app was taken for deletion")
            } catch SpotError.failed(_, let message, _) {
                XCTAssertEqual(message, "Notes is part of macOS, so it cannot be uninstalled.")
            }
        }
    }
}
