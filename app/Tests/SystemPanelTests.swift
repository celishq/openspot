import XCTest
@testable import OpenspotCore

@MainActor
final class SystemPanelTests: PanelCase {
    private var started: [Process] = []

    private var tools: URL {
        folder.appendingPathComponent("tools")
    }

    override func setUpFolder() throws {
        try FileManager.default.createDirectory(at: tools, withIntermediateDirectories: true)
        let tool = { (name: String, body: String) in try "#!/bin/sh\n\(body)\n".writeScript(to: self.tools.appendingPathComponent(name)) }
        try tool("ps", "case \"$*\" in -xo*) cat '\(folder.path)/processes' ;; *) exec /bin/ps \"$@\" ;; esac")
        try tool("lsof", "printf 'p41\\nfcwd\\nn\(folder.path)/site\\n'")
        try tool("pmset", "echo ' -InternalBattery-0 (id=1)\t84%; discharging; 3:12 remaining present: true'")
        try tool("df", "printf 'Filesystem 1024-blocks Used Available\\n/dev/disk3s5 1000000 400000 600000\\n'")
        try tool("system_profiler", "printf '%s\\n' '      Connected:' '          Keyboard:' '              Battery Level: 64%'")
        try tool("sysctl", "echo 'total = 2048.00M  used = 512.00M  free = 1536.00M'")
    }

    override func runs(files: AppPlaces) -> SpotRuns {
        let host = host!
        let environment = runEnvironment.merging(["PATH": tools.path + ":/usr/bin:/bin"]) { _, new in new }
        return SpotRuns(environment: environment, clock: runClock, stopPause: stopPause, prepare: { await host.prepare($0, glyphs: $1) }, timers: folder.appendingPathComponent("config/timers.json"))
    }

    override func tearDown() async throws {
        for process in started where process.isRunning {
            kill(process.processIdentifier, SIGKILL)
            process.waitUntilExit()
        }
        try await super.tearDown()
    }

    private func list(_ lines: [String]) throws {
        try (lines.joined(separator: "\n") + "\n").write(to: folder.appendingPathComponent("processes"), atomically: true, encoding: .utf8)
    }

    private func start(_ script: String) throws -> Process {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        process.arguments = ["-c", script]
        let ready = Pipe()
        process.standardOutput = ready
        try process.run()
        _ = ready.fileHandleForReading.readData(ofLength: 1)
        started.append(process)
        return process
    }

    private func open() async throws {
        try FileManager.default.copyItem(at: Repo.spot("system"), to: spots.appendingPathComponent("system.spot"))
        takeCalls()
        await model.reload()
        model.isShown = true
        model.panelWillShow()
        model.press("system")
        try await wait("the apps") { !self.titles.isEmpty && self.model.runsByID["system"]?.calls.isEmpty == true && !self.model.runs.isShowing }
    }

    private func pick(_ title: String) throws {
        model.pick(try XCTUnwrap(model.openItems?.shown.first { $0.title == title }), of: try XCTUnwrap(model.openEntry))
    }

    private func part(_ id: String) -> SpotPart? {
        model.openParts?.parts.first { $0.id == id }
    }

    func testTheSheetListsEachAppOnceAndLeavesOutMacOSAndOpenspot() async throws {
        try list([
            "11 1 10.0 1048576 01:00 /Applications/Big.app/Contents/MacOS/Big",
            "12 11 30.0 1048576 01:00 /Applications/Big.app/Contents/Frameworks/Big Helper.app/Contents/MacOS/Big Helper",
            "21 1 90.0 2048 01:00 /System/Library/CoreServices/Dock.app/Contents/MacOS/Dock",
            "22 1 90.0 2048 01:00 /Applications/Openspot.app/Contents/MacOS/Openspot",
            "23 22 90.0 2048 01:00 node",
            "41 1 60.0 2048 2-01:00:00 /opt/homebrew/bin/node"
        ])

        try await open()

        XCTAssertEqual(titles, ["node", "Big"])
        XCTAssertEqual(model.openItems?.shown.map(\.subtitle), ["site", "2 processes"])
        XCTAssertEqual(model.openItems?.shown.last?.number?.text, "40% · 2.0 GB")
        XCTAssertNil(part("kill-ticked"))
    }

    func testTheListKeepsItsOrderUntilTheSortChanges() async throws {
        try list(["11 1 50 1024 01:00 /Applications/A.app/Contents/MacOS/A", "12 1 20 4096 01:00 /Applications/B.app/Contents/MacOS/B"])
        try await open()
        XCTAssertEqual(titles, ["A", "B"])

        try list(["11 1 1 1024 01:00 /Applications/A.app/Contents/MacOS/A", "12 1 80 4096 01:00 /Applications/B.app/Contents/MacOS/B"])
        try pick("B")
        try await wait("the new numbers") { self.model.openItems?.shown.last?.number?.text == "80% · 4 MB" }
        XCTAssertEqual(titles, ["A", "B"])

        model.pressPart(try XCTUnwrap(part("memory")))
        try await wait("the new order") { self.titles == ["B", "A"] }
    }

    func testTheSideArrowsMoveBetweenTheGaugesAndDownGoesToTheApps() async throws {
        try list(["11 1 50 1024 01:00 /Applications/A.app/Contents/MacOS/A"])
        try await open()
        let press = { (key: String) in _ = self.model.handlePanelKey(ActionKey(name: key)) }

        press("up")
        XCTAssertEqual(model.openParts?.selectedPart?.id, "cpu")
        press("right")
        XCTAssertEqual(model.openParts?.selectedPart?.id, "memory")
        press("right")
        XCTAssertEqual(model.openParts?.selectedPart?.id, "devices")
        XCTAssertTrue(model.handlePanelKey(ActionKey(name: "left", isCommand: true)))
        XCTAssertEqual(model.openParts?.selectedPart?.id, "cpu")
        XCTAssertTrue(model.handlePanelKey(ActionKey(name: "right", isCommand: true)))
        XCTAssertEqual(model.openParts?.selectedPart?.id, "devices")
        press("left")
        XCTAssertEqual(model.openParts?.selectedPart?.id, "memory")
        press("down")
        XCTAssertNil(model.openParts?.selectedPart)
        XCTAssertEqual(model.openItems?.selectedItem?.title, "A")
    }

    func testTheDevicesGaugeOpensAPageOfTheDevices() async throws {
        try list(["11 1 50 1024 01:00 /Applications/A.app/Contents/MacOS/A"])
        try await open()

        model.pressPart(try XCTUnwrap(part("devices")))

        try await wait("the devices") { self.titles == ["Keyboard"] }
    }

    func testTheKillEndsTheAppsTheToastNamesAndSparesOneTickedLater() async throws {
        let polite = try start("echo; exec sleep 600")
        let stubborn = try start("trap '' TERM; echo; while :; do sleep 1; done")
        let spared = try start("echo; exec sleep 600")
        try list([
            "\(polite.processIdentifier) 1 50 1024 01:00 /Applications/Polite.app/Contents/MacOS/Polite",
            "\(stubborn.processIdentifier) 1 40 1024 01:00 /Applications/Stub \"Born\".app/Contents/MacOS/Stub",
            "\(spared.processIdentifier) 1 30 1024 01:00 /Applications/Spared.app/Contents/MacOS/Spared"
        ])
        try await open()
        try pick("Polite")
        try await wait("one tick") { self.part("kill-ticked")?.title?.hasPrefix("Kill 1 ") == true }
        try pick("Stub \"Born\"")
        try await wait("two ticks") { self.part("kill-ticked")?.title?.hasPrefix("Kill 2 ") == true }

        model.pressPart(try XCTUnwrap(part("kill-ticked")))
        let toast = try XCTUnwrap(model.toasts.queue.first { $0.note.fix == .wait })
        XCTAssertEqual(toast.note.words, "Killing Polite and Stub \"Born\". Unsaved work is lost.")
        try pick("Spared")
        try await wait("three ticks") { self.part("kill-ticked")?.title?.hasPrefix("Kill 3 ") == true }
        XCTAssertTrue(polite.isRunning)
        model.toasts.dismiss(toast.id)

        try await wait("the end of both") { !polite.isRunning && !stubborn.isRunning }
        XCTAssertTrue(spared.isRunning)
    }

    func testTheKillOfOneRowSparesTheTickedOnes() async throws {
        let one = try start("echo; exec sleep 600")
        let ticked = try start("echo; exec sleep 600")
        try list([
            "\(one.processIdentifier) 1 50 1024 01:00 /Applications/One.app/Contents/MacOS/One",
            "\(ticked.processIdentifier) 1 40 1024 01:00 /Applications/Ticked.app/Contents/MacOS/Ticked"
        ])
        try await open()
        try pick("Ticked")
        try await wait("the tick") { self.part("kill-ticked") != nil }
        let entry = try XCTUnwrap(model.openEntry)

        model.run(try XCTUnwrap(entry.spot.frameActions.first { $0.id == "kill" }), on: SpotsModel.Target(entry: entry, item: model.openItems?.shown.first { $0.title == "One" }))
        model.toasts.dismiss(try XCTUnwrap(model.toasts.queue.first { $0.note.fix == .wait }).id)

        try await wait("its end") { !one.isRunning }
        XCTAssertTrue(ticked.isRunning)
    }
}
