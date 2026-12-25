import XCTest
@testable import OpenspotCore

final class ShortcutsSpotTests: RepoSpotsCase {
    private func shortcuts() throws -> Spot {
        try shipped("Shortcuts")
    }

    private static func fakeShortcuts(in folder: URL, loose: String = "printf '%s\\n' 'Say \\ \"hi\" (now)' 'Take a break'") throws {
        let script = """
        #!/bin/sh
        echo "$1" >> '\(folder.path)/shortcuts-calls'
        case "$1 $2 $3" in
          'list --folders ') echo Media ;;
          'list --folder-name Media') echo 'Video to audio' ;;
          'list --folder-name none') \(loose) ;;
          run*|view*)
            printf '%s\\n' "$@" > '\(folder.path)/shortcuts-args'
            [ -f '\(folder.path)/fail' ] && { echo 'Error: The operation could not be completed.' >&2; exit 1; }
            out=''
            previous=''
            for a; do
              [ "$previous" = -o ] && out=$a
              [ "$previous" = -i ] && cat "$a" > '\(folder.path)/given' 2>/dev/null
              previous=$a
            done
            [ -n "$out" ] && [ -f '\(folder.path)/result' ] && cp '\(folder.path)/result' "$out"
            ;;
        esac
        exit 0

        """
        try script.writeScript(to: folder.appendingPathComponent("tools/shortcuts"))
    }

    private func shortcut(_ title: String, of shortcuts: Spot) async throws -> SpotItem {
        let lines = try await shortcuts.items(timeout: 60)
        return try XCTUnwrap(lines.items.first { $0.title == title })
    }

    private func runArguments(in folder: URL) throws -> [String] {
        try read("shortcuts-args", in: folder).split(separator: "\n").map(String.init)
    }

    func testEachShortcutIsARowUnderItsFolderWithTheIconOfShortcuts() async throws {
        let shortcuts = try shortcuts()
        XCTAssertEqual(shortcuts.file, "/System/Applications/Shortcuts.app")
        try await withPrivateHome { folder in
            try Self.fakeShortcuts(in: folder)

            let lines = try await shortcuts.items(timeout: 60)

            XCTAssertEqual(lines.errors, [])
            XCTAssertEqual(lines.items.map(\.title), ["Say \\ \"hi\" (now)", "Take a break", "Video to audio"])
            XCTAssertEqual(lines.items.map(\.carried), [[], [], [TextBlock.Field(key: "openspot.item.data.place", value: "Media")]])
            XCTAssertEqual(Set(lines.items.map(\.iconFile)), ["/System/Applications/Shortcuts.app"])
        }
    }

    private static func frames(of shortcuts: Spot, event: String? = nil) async throws -> [String] {
        var frames: [String] = []
        for try await frame in ScriptProcess(url: shortcuts.url, arguments: ["show"], mode: .once(input: event.map { "input.openspot.event=\($0)\n" }), limit: 60, dataName: shortcuts.dataName, base: TestEnvironment.values).start() {
            frames.append(frame)
        }
        return frames
    }

    func testAReadShowsTheKeptRowsFirstAndSendsFreshRowsOnlyWhenTheyChanged() async throws {
        let shortcuts = try shortcuts()
        try await withPrivateHome { folder in
            try Self.fakeShortcuts(in: folder)

            let first = try await Self.frames(of: shortcuts)
            let same = try await Self.frames(of: shortcuts)
            try Self.fakeShortcuts(in: folder, loose: "echo 'Make a GIF'")
            let changed = try await Self.frames(of: shortcuts)

            XCTAssertEqual(first.count, 1)
            XCTAssertEqual(same, first)
            XCTAssertEqual(changed.count, 2)
            XCTAssertEqual(changed.first, first.first)
            XCTAssertEqual(Frame(text: changed.last ?? "").items.map(\.title), ["Make a GIF", "Video to audio"])
        }
    }

    func testAPanelOpenShowsTheKeptRowsAndAsksShortcutsNothing() async throws {
        let shortcuts = try shortcuts()
        try await withPrivateHome { folder in
            try Self.fakeShortcuts(in: folder)
            let first = try await Self.frames(of: shortcuts)
            let calls = folder.appendingPathComponent("shortcuts-calls")
            try FileManager.default.removeItem(at: calls)
            try Self.fakeShortcuts(in: folder, loose: "echo 'Make a GIF'")

            let opened = try await Self.frames(of: shortcuts, event: "openspot.panel.open")

            XCTAssertEqual(opened, first)
            XCTAssertFalse(FileManager.default.fileExists(atPath: calls.path))
        }
    }

    func testAListThatFailsLeavesTheKeptRows() async throws {
        let shortcuts = try shortcuts()
        try await withPrivateHome { folder in
            try Self.fakeShortcuts(in: folder)
            let first = try await Self.frames(of: shortcuts)
            try "#!/bin/sh\nexit 1\n".writeScript(to: folder.appendingPathComponent("tools/shortcuts"))

            let failed = try await Self.frames(of: shortcuts)
            try Self.fakeShortcuts(in: folder)
            let after = try await Self.frames(of: shortcuts)

            XCTAssertEqual(failed, first)
            XCTAssertEqual(after, first)
        }
    }

    func testEnterRunsTheShortcutAndCopiesItsText() async throws {
        let shortcuts = try shortcuts()
        try await withPrivateHome { folder in
            try Self.fakeShortcuts(in: folder)
            try "18°C, sunny\nWind 3 m/s".write(to: folder.appendingPathComponent("result"), atomically: true, encoding: .utf8)
            let row = try await shortcut("Say \\ \"hi\" (now)", of: shortcuts)

            try await shortcuts.handle(row, timeout: 60)

            let arguments = try runArguments(in: folder)
            XCTAssertEqual(Array(arguments.prefix(3)), ["run", "Say \\ \"hi\" (now)", "-o"])
            XCTAssertFalse(arguments.contains("-i"))
            XCTAssertEqual(try read("clipboard", in: folder), "18°C, sunny\nWind 3 m/s")
            XCTAssertEqual(self.toasts(in: folder), ["Copied the result of Say \\ \"hi\" (now)."])
        }
    }

    func testAShortcutWithNoResultSaysThatItRan() async throws {
        let shortcuts = try shortcuts()
        try await withPrivateHome { folder in
            try Self.fakeShortcuts(in: folder)
            let row = try await shortcut("Take a break", of: shortcuts)

            try await shortcuts.handle(row, timeout: 60)

            XCTAssertEqual(self.toasts(in: folder), ["Ran Take a break."])
            XCTAssertFalse(FileManager.default.fileExists(atPath: folder.appendingPathComponent("clipboard").path))
        }
    }

    func testAFileResultIsCopiedAsAFileOfItsKind() async throws {
        let shortcuts = try shortcuts()
        try await withPrivateHome { folder in
            try Self.fakeShortcuts(in: folder)
            try "#!/bin/sh\n[ \"$1\" = notify ] || printf '%s\\n' \"$@\" > '\(folder.path)/openspot-args'\n\(Self.fakeOpenspot(in: folder))\n".writeScript(to: folder.appendingPathComponent("tools/openspot"))
            let png = try XCTUnwrap(Data(base64Encoded: "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg=="))
            try png.write(to: folder.appendingPathComponent("result"))
            let row = try await shortcut("Video to audio", of: shortcuts)

            try await shortcuts.handle(row, timeout: 60)

            let copy = try read("openspot-args", in: folder).split(separator: "\n").map(String.init)
            XCTAssertEqual(Array(copy.prefix(2)), ["clipboard", "copy"])
            let file = try XCTUnwrap(copy.last)
            XCTAssertEqual(URL(fileURLWithPath: file).lastPathComponent, "Video to audio.png")
            XCTAssertEqual(try Data(contentsOf: URL(fileURLWithPath: file)), png)
            XCTAssertEqual(self.toasts(in: folder), ["Copied the result of Video to audio."])
        }
    }

    func testCommandEnterRunsTheShortcutWithTheCopiedText() async throws {
        let shortcuts = try shortcuts()
        try await withPrivateHome { folder in
            try Self.fakeShortcuts(in: folder)
            try "hello there".write(to: folder.appendingPathComponent("clipboard"), atomically: true, encoding: .utf8)
            let lines = try await shortcuts.items(timeout: 60)
            let row = try XCTUnwrap(lines.items.first { $0.title == "Take a break" })
            let action = try XCTUnwrap(lines.actions.first { $0.id == "clipboard" })
            XCTAssertEqual(action.title, "Run with clipboard")
            XCTAssertEqual(action.key, ActionKey(name: "return", isCommand: true))

            try await shortcuts.handle(action.callName, [row.run], timeout: 60)

            let arguments = try runArguments(in: folder)
            XCTAssertEqual(Array(arguments.prefix(3)), ["run", "Take a break", "-i"])
            XCTAssertEqual(try read("given", in: folder), "hello there")
            XCTAssertFalse(FileManager.default.fileExists(atPath: folder.appendingPathComponent("direct").path))
        }
    }

    func testARunLeavesNoCopiedTextNorResultOnDisk() async throws {
        let shortcuts = try shortcuts()
        try await withPrivateHome { folder in
            try Self.fakeShortcuts(in: folder)
            try "secret".write(to: folder.appendingPathComponent("clipboard"), atomically: true, encoding: .utf8)
            try "result".write(to: folder.appendingPathComponent("result"), atomically: true, encoding: .utf8)
            func traces() throws -> [String] {
                let arguments = try runArguments(in: folder)
                return zip(arguments, arguments.dropFirst()).filter { ["-i", "-o"].contains($0.0) }.map(\.1).filter { FileManager.default.fileExists(atPath: ($0 as NSString).deletingLastPathComponent) }
            }

            try await shortcuts.perform("clipboard", input: "input.openspot.item=Take a break\n", timeout: 60)
            XCTAssertEqual(try traces(), [])
            FileManager.default.createFile(atPath: folder.appendingPathComponent("fail").path, contents: nil)
            do {
                try await shortcuts.perform("clipboard", input: "input.openspot.item=Take a break\n", timeout: 60)
                XCTFail("A failed run did not fail")
            } catch is SpotError {}
            XCTAssertEqual(try traces(), [])
        }
    }

    func testDroppedFilesAreTheInputOfTheNextPickOnly() async throws {
        let shortcuts = try shortcuts()
        try await withPrivateHome { folder in
            try Self.fakeShortcuts(in: folder)
            let files = ["a.mov", "b c.mov"].map { folder.appendingPathComponent($0).path }

            try await shortcuts.give(files, to: "hand", timeout: 60)
            let sheet = try await shortcuts.items(timeout: 60)
            let row = try XCTUnwrap(sheet.items.first { $0.title == "Video to audio" })
            try await shortcuts.handle(row, timeout: 60)
            let first = try runArguments(in: folder)
            let after = try await shortcuts.items(timeout: 60)
            try await shortcuts.handle(row, timeout: 60)
            let second = try runArguments(in: folder)

            XCTAssertEqual(sheet.root?.value("title"), "Run with 2 files")
            XCTAssertEqual(sheet.actions.first { $0.id == "cancel" }?.key, ActionKey(name: "escape"))
            XCTAssertEqual(Array(first.prefix(6)), ["run", "Video to audio", "-i", files[0], "-i", files[1]])
            XCTAssertNil(after.root?.value("title"))
            XCTAssertFalse(second.contains("-i"))
        }
    }

    func testOpeningThePanelOrCancelDropsTheFilesThatNoPickTook() async throws {
        let shortcuts = try shortcuts()
        try await withPrivateHome { folder in
            try Self.fakeShortcuts(in: folder)
            let file = folder.appendingPathComponent("a.mov").path

            try await shortcuts.give([file], to: "hand", timeout: 60)
            let dropped = try await shortcuts.items(timeout: 60)
            let reopened = try await shortcuts.items(input: "input.openspot.event=openspot.panel.open\n", timeout: 60)
            try await shortcuts.give([file], to: "hand", timeout: 60)
            try await shortcuts.handle("cancel", timeout: 60)
            let cancelled = try await shortcuts.items(timeout: 60)

            XCTAssertEqual(dropped.root?.value("title"), "Run with a.mov")
            XCTAssertNil(reopened.root?.value("title"))
            XCTAssertNil(cancelled.root?.value("title"))
        }
    }

    func testOpenInShortcutsShowsTheShortcutThere() async throws {
        let shortcuts = try shortcuts()
        try await withPrivateHome { folder in
            try Self.fakeShortcuts(in: folder)
            let lines = try await shortcuts.items(timeout: 60)
            let row = try XCTUnwrap(lines.items.first { $0.title == "Video to audio" })
            let action = try XCTUnwrap(lines.actions.first { $0.id == "edit" })
            XCTAssertEqual(action.title, "Open in Shortcuts")
            XCTAssertEqual(action.key, ActionKey(name: "e", isCommand: true))

            try await shortcuts.handle(action.callName, [row.run], timeout: 60)

            XCTAssertEqual(try runArguments(in: folder), ["view", "Video to audio"])
        }
    }

    func testItsSandboxLetsItOpenTheShortcutsApp() throws {
        let words = try XCTUnwrap(try shortcuts().fence(in: [:])).words(data: "/tmp/d", temp: "/tmp/t", home: "/tmp/h")

        XCTAssertFalse(try XCTUnwrap(words.last).contains("(deny lsopen)"))
        XCTAssertEqual(SpotReach(spot: try shortcuts()).level, .seesWhatYouGive)
    }

    func testAFailedRunSaysSoAndLinksTheShortcutInShortcuts() async throws {
        let shortcuts = try shortcuts()
        try await withPrivateHome { folder in
            try Self.fakeShortcuts(in: folder)
            FileManager.default.createFile(atPath: folder.appendingPathComponent("fail").path, contents: Data())
            let row = try await shortcut("Take a break", of: shortcuts)

            do {
                try await shortcuts.handle(row, timeout: 60)
                XCTFail("A failed run passed")
            } catch SpotError.failed(_, let message, fix: let link?) {
                XCTAssertEqual(message, "Take a break stopped before it finished. Open it in Shortcuts to see which step failed.")
                XCTAssertEqual(link.absoluteString, "shortcuts://open-shortcut?name=Take%20a%20break")
            }
        }
    }
}
