import XCTest
@testable import OpenspotCore

@MainActor
final class SystemPanelTests: PanelCase {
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

    private func list(_ lines: [String]) throws {
        try (lines.joined(separator: "\n") + "\n").write(to: folder.appendingPathComponent("processes"), atomically: true, encoding: .utf8)
    }

    private func open() async throws {
        for id in ["system", "processes"] {
            try FileManager.default.copyItem(at: Repo.spot(id), to: spots.appendingPathComponent("\(id).spot"))
        }
        takeCalls()
        await model.reload()
        model.isShown = true
        model.panelWillShow()
        model.press("system")
        try await wait("the devices") { !self.titles.isEmpty && self.model.runsByID["system"]?.calls.isEmpty == true && !self.model.runs.isShowing }
    }

    private func part(_ id: String) -> SpotPart? {
        model.openParts?.parts.first { $0.id == id }
    }

    func testTheSideArrowsMoveBetweenTheGaugesAndDownGoesToTheDevices() async throws {
        try list(["11 1 50 1024 01:00 /Applications/A.app/Contents/MacOS/A"])
        try await open()
        let press = { (key: String) in _ = self.model.handlePanelKey(ActionKey(name: key)) }

        press("up")
        XCTAssertEqual(model.openParts?.selectedPart?.id, "cpu")
        press("right")
        XCTAssertEqual(model.openParts?.selectedPart?.id, "memory")
        XCTAssertTrue(model.handlePanelKey(ActionKey(name: "left", isCommand: true)))
        XCTAssertEqual(model.openParts?.selectedPart?.id, "cpu")
        XCTAssertTrue(model.handlePanelKey(ActionKey(name: "right", isCommand: true)))
        XCTAssertEqual(model.openParts?.selectedPart?.id, "memory")
        press("down")
        XCTAssertNil(model.openParts?.selectedPart)
        XCTAssertEqual(model.openItems?.selectedItem?.title, "Keyboard")
    }

    func testTheSheetListsTheDevicesUnderTheGauges() async throws {
        try list(["11 1 50 1024 01:00 /Applications/A.app/Contents/MacOS/A"])

        try await open()

        XCTAssertEqual(titles, ["Keyboard"])
        XCTAssertEqual(model.openItems?.shown.first?.number?.text, "64%")
    }

    func testTheMemoryGaugeOpensProcessesSortedByMemory() async throws {
        try list(["11 1 50 1024 01:00 /Applications/A.app/Contents/MacOS/A", "12 1 20 4096 01:00 /Applications/B.app/Contents/MacOS/B"])
        try await open()

        model.pressPart(try XCTUnwrap(part("memory")))

        try await wait("the apps by memory") { self.titles == ["B", "A"] }
    }
}
