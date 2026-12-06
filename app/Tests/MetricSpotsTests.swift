import XCTest
@testable import OpenspotCore

@MainActor
final class MetricSpotsTests: SpotRunsCase {
    private final class FakeMac: MacEvents, @unchecked Sendable {
        var sample = LoadSample(busy: 0, total: 0, memory: 0)

        func listen(_ heard: @escaping @MainActor (AppSignal) -> Void) {}

        var clipboardCount: Int {
            0
        }

        var idleSeconds: TimeInterval {
            0
        }

        func measureLoad() -> LoadSample {
            sample
        }
    }

    private let mac = FakeMac()
    private let fake = FakeClock()

    override func setUp() async throws {
        try await super.setUp()
        let tools = folder.appendingPathComponent("tools")
        try FileManager.default.createDirectory(at: tools, withIntermediateDirectories: true)
        let tool = { (name: String, answer: String) in
            try "#!/bin/sh\necho \(name) >> '\(self.path("tools.log"))'\nprintf '%s\\n' '\(answer)'\n".writeScript(to: tools.appendingPathComponent(name))
        }
        try tool("pmset", " -InternalBattery-0 (id=1)\t84%; discharging; 3:12 remaining present: true")
        try tool("df", "Filesystem 1024-blocks Used Available\n/dev/disk3s5 1000000 400000 600000")
        try tool("system_profiler", "")
        var environment = ProcessInfo.processInfo.environment
        environment["PATH"] = tools.path + ":/usr/bin:/bin"
        environment["OPENSPOT_CONFIG"] = folder.appendingPathComponent("config").path
        runs = SpotRuns(environment: environment, clock: fake.value, stopPause: 0.2)
        try copy("system")
    }

    private func copy(_ name: String) throws {
        let source = Repo.spot(name).appendingPathComponent("\(name).sh")
        let lines = try String(contentsOf: source, encoding: .utf8).components(separatedBy: "\n")
        let header = lines.dropFirst().prefix { $0.hasPrefix("#") }.count + 1
        let body = lines.prefix(header) + ["echo $$ >> '\(path("pids"))'"] + lines.dropFirst(header)
        let toml = try String(contentsOf: source.deletingLastPathComponent().appendingPathComponent(Manifest.fileName), encoding: .utf8)
        try body.joined(separator: "\n").writeScript(to: folder.appendingPathComponent("\(name).spot/\(name).sh"), toml: toml)
        let readers = folder.appendingPathComponent("\(name).spot/\(name)")
        try? FileManager.default.removeItem(at: readers)
        try FileManager.default.copyItem(at: Repo.spot(name).appendingPathComponent(name), to: readers)
    }

    private func part(_ id: String) -> String? {
        runs.sheets["system"]?.state.face.parts.first { $0.id == id }?.number?.text
    }

    func testSystemReadsAnEventOfTheMacAndNoClock() throws {
        let read = try XCTUnwrap(try scanned().spots.first { $0.id == "system" }?.triggers)

        XCTAssertTrue(read.shows)
        XCTAssertNil(read.every)
    }

    func testTheMenuBarShowsTheCPUTheMemoryAndTheBatteryInOneItem() async throws {
        menuBar = ["system"]
        runs.listen(to: mac)
        mac.sample = LoadSample(busy: 0, total: 100, memory: 40)
        _ = try scanned()
        try await wait("the first read") { self.runs.watchesLoad && !self.runs.isShowing }

        mac.sample = LoadSample(busy: 30, total: 200, memory: 55)
        try await wait("the sleep of the load") { self.fake.isSleeping(for: 5) }
        fake.advance(by: 5)

        try await wait("the item") { self.runs.sheets["system"]?.reading.value?.title == "CPU 30%  Mem 55%  Bat 84%" && !self.runs.isShowing }
    }

    func testTheBatteryReadsAgainWhenThePowerSourceChanges() async throws {
        runs.listen(to: mac)
        _ = try scanned()
        runs.take(panel: ["system"])
        runs.panelOpened()
        try await wait("the first read") { self.part("battery") == "84%" && !self.runs.isShowing }
        XCTAssertEqual(log("tools.log").filter { $0 == "pmset" }, ["pmset"])

        runs.raise(.named(EventName.powerChange, value: "ac"))

        try await wait("the read of the change") { self.log("tools.log").filter { $0 == "pmset" }.count == 2 && !self.runs.isShowing }
    }

    func testTheDiskReadsAgainWhenADiskMounts() async throws {
        runs.listen(to: mac)
        _ = try scanned()
        runs.take(panel: ["system"])
        runs.panelOpened()
        try await wait("the first read") { self.part("disk") == "40%" && !self.runs.isShowing }

        runs.raise(.named(EventName.diskMount, value: "/Volumes/Backup"))

        try await wait("the read of the mount") { self.log("tools.log").filter { $0 == "df" }.count == 2 && !self.runs.isShowing }
    }

    func testSystemsSheetShowsItsNumbersInOneRowOverTheTopProcessesAndTheSwapAndKeepsTheBluetoothReport() async throws {
        try copy("system")
        let script = folder.appendingPathComponent("system.spot/system.sh")
        var frames: [String] = []

        for (handler, input) in [("show", ""), ("openspot.system.load", "input.openspot.cpu=12\ninput.openspot.memory=40\n")] {
            var frame = ""
            for try await text in ScriptProcess(url: script, arguments: [handler], mode: .once(input: input), limit: 60, dataName: "system", base: runs.environment).start() { frame += text }
            frames.append(frame)
        }

        for frame in frames {
            XCTAssertTrue(frame.contains("box=gauges\nclass=grid grid-cols-5 "), frame)
            XCTAssertTrue(frame.contains("text=top-cpu-head\nparent=list\nclass=font-section\nvalue=CPU\n\nbox=top-cpu\nparent=list\n\nnumber=cpu-1\n"), frame)
            XCTAssertTrue(frame.contains("number=swap\nparent=top-memory\ntitle=Swap\n"), frame)
            XCTAssertFalse(frame.contains("text=mac\n"), frame)
        }
        XCTAssertEqual(log("tools.log").filter { $0 == "system_profiler" }, ["system_profiler"])
    }

    func testSystemsRowsShowTheirValueAndOpenActivityMonitorOrBluetoothSettings() async throws {
        try copy("system")
        try "#!/bin/sh\nprintf '%s\\n' \"$*\" >> '\(path("open.log"))'\n".writeScript(to: folder.appendingPathComponent("tools/open"))
        let script = folder.appendingPathComponent("system.spot/system.sh")
        func run(_ handler: String, input: String = "") async throws -> String {
            var text = ""
            for try await frame in ScriptProcess(url: script, arguments: [handler], mode: .once(input: input), limit: 60, dataName: "system", base: runs.environment).start() { text += frame }
            return text
        }

        let frame = try await run("show")
        let rows = Frame(text: frame).items
        let process = try XCTUnwrap(rows.first { $0.run == "cpu-1" })
        _ = try await run("press", input: "input.openspot.item=\(process.run)\n")
        _ = try await run("press", input: "input.openspot.item=device-1\n")

        XCTAssertNotNil(process.number, frame)
        XCTAssertEqual(process.openTitle, "Activity Monitor")
        XCTAssertEqual(log("open.log"), ["-a Activity Monitor", "x-apple.systempreferences:com.apple.BluetoothSettings"])
    }

    func testSystemShowsTheBatteryAndTheCPUOfNowWhenThePanelOpensAgain() async throws {
        try copy("system")
        let tools = folder.appendingPathComponent("tools")
        try "#!/bin/sh\nprintf '%s\\n' '0.0 launchd'\n".writeScript(to: tools.appendingPathComponent("ps"))
        let script = folder.appendingPathComponent("system.spot/system.sh")
        func run(_ handler: String, input: String = "") async throws -> String {
            var text = ""
            for try await frame in ScriptProcess(url: script, arguments: [handler], mode: .once(input: input), limit: 60, dataName: "system", base: runs.environment).start() { text += frame }
            return text
        }

        _ = try await run("show", input: "input.openspot.event=openspot.panel.open\n")
        _ = try await run("openspot.system.load", input: "input.openspot.cpu=100\ninput.openspot.memory=40\n")
        try "#!/bin/sh\nprintf '%s\\n' ' -InternalBattery-0 (id=1)\t60%; discharging; 1:30 remaining present: true'\n".writeScript(to: tools.appendingPathComponent("pmset"))
        let frame = try await run("show", input: "input.openspot.event=openspot.panel.open\n")

        XCTAssertTrue(frame.contains("title=Battery\nvalue=60\n"), frame)
        XCTAssertTrue(frame.contains("title=CPU\nmax=100\nunit=%\nvalue=0\n"), frame)
    }

    func testSystemReadsTheBatteryAndTheDevicesAgainOverWhatAnOlderFormKept() async throws {
        let data = ScriptProcess.dataFolder(base: runs.environment, dataName: "system")
        try FileManager.default.createDirectory(at: data, withIntermediateDirectories: true)
        try "text=battery\nvalue=50%\n".write(to: data.appendingPathComponent("battery"), atomically: true, encoding: .utf8)
        try "text=devices\nvalue=50%\n".write(to: data.appendingPathComponent("devices"), atomically: true, encoding: .utf8)
        runs.listen(to: mac)
        _ = try scanned()
        runs.take(panel: ["system"])
        runs.panelOpened()
        let number = { (id: String) in self.runs.sheets["system"]?.state.face.parts.first { $0.id == id }?.number?.text }

        try await wait("the numbers") { number("battery") == "84%" && number("devices") == "–" && !self.runs.isShowing }
    }

    func testSystemDrawsItsOwnCardOfTheBatteryTheCPUTheMemoryAndTheDevicesAtTheirEvents() async throws {
        runs.listen(to: mac)
        mac.sample = LoadSample(busy: 10, total: 100, memory: 40)
        let scan = try scanned()
        runs.take(panel: ["system"])
        runs.panelOpened()
        let titles = { Dictionary((self.runs.sheets["system"]?.state.face.parts ?? []).map { ($0.id, $0.number?.text ?? "") }) { first, _ in first } }
        let triggers = try XCTUnwrap(scan.spots.first { $0.id == "system" }?.triggers)
        XCTAssertTrue(triggers.shows)
        XCTAssertNil(triggers.every)
        try await wait("the first read") { titles()["battery"] == "84%" && titles()["devices"] == "–" && titles()["disk"] == "40%" && titles()["memory"] != nil && !self.runs.isShowing }

        mac.sample = LoadSample(busy: 30, total: 200, memory: 55)
        try await wait("the sleep of the load") { self.fake.isSleeping(for: 5) }
        fake.advance(by: 5)
        try await wait("the load") { titles()["memory"] == "55%" && titles()["cpu"] == "20%" && !self.runs.isShowing }
        runs.raise(.named(EventName.powerChange, value: "ac"))
        try await wait("the read of the power") { self.log("tools.log").filter { $0 == "pmset" }.count == 2 && !self.runs.isShowing }
        runs.raise(.named(EventName.deviceConnect, value: "Keyboard"))
        try await wait("the read of the device") { self.log("tools.log").filter { $0 == "system_profiler" }.count == 2 && !self.runs.isShowing }
    }
}
