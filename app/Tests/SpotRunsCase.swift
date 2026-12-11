import XCTest
@testable import OpenspotCore

@MainActor
class SpotRunsCase: XCTestCase, FolderCase {
    var folder: URL!
    var runs: SpotRuns!
    let clock = FakeClock(isReal: true)
    var time: Date {
        get { clock.time }
        set { clock.advance(by: newValue.timeIntervalSince(clock.time)) }
    }
    var menuBar: Set<String> = []
    var callSockets: [CommandSocket] = []

    override func setUp() async throws {
        folder = try temporaryFolder()
        runs = runs(environment: environment)
    }

    var environment: [String: String] {
        ProcessInfo.processInfo.environment.merging(["OPENSPOT_CONFIG": folder.path, "HOME": folder.appendingPathComponent("home").path]) { _, new in new }
    }

    func runs(environment: [String: String]) -> SpotRuns {
        SpotRuns(environment: environment, clock: clock.value, stopPause: 0.2, cache: SpotCache(folder: folder.appendingPathComponent("cache")))
    }

    override func tearDown() async throws {
        callSockets.forEach { $0.close() }
        runs.quit()
    }

    func exists(_ name: String) -> Bool {
        FileManager.default.fileExists(atPath: path(name))
    }

    func log(_ name: String = "log") -> [String] {
        lines(of: name, keepsBlank: true)
    }

    @discardableResult
    func script(_ name: String = "script", toml: String = "", log: String = "log", _ body: String = "") throws -> URL {
        let url = folder.spotFile(name)
        try TestSpot(toml: toml.contains("places") ? toml : "places = ['card', 'menubar']\n" + toml, body: "echo $$ >> '\(path("pids"))'\necho \"$*\" >> '\(path(log))'\n\(body)").write(to: url)
        return url
    }

    @discardableResult
    func script(body: String) throws -> URL {
        try script("script", toml: "", body)
    }

    func takeCalls(limits: CommandConnection.Limits = CommandConnection.Limits()) {
        listen(CommandAPI(mac: Mac(), places: .test(["HOME": folder.appendingPathComponent("home").path, "OPENSPOT_CONFIG": folder.path]), app: FakeRunningApp(), runs: runs), limits: limits)
    }

    func listen(_ api: CommandAPI, limits: CommandConnection.Limits = CommandConnection.Limits()) {
        runs.api = api
        callSockets.forEach { $0.close() }
        let home = URL(fileURLWithPath: environment["HOME"] ?? folder.appendingPathComponent("home").path).appendingPathComponent(".config/openspot")
        callSockets = [folder, home].compactMap { CommandSocket(folder: $0, api: api, limits: limits) }
    }

    func scanned() throws -> ScanResult {
        let load = KeptScan.shared.load(SpotsFolder(url: folder))
        let scan = try load.result(hosted: [])
        XCTAssertEqual(scan.refused, [])
        var stamps: [String: FileStamp] = [:]
        for script in scan.scripts { stamps[script.id] = load.stamp(of: script) }
        runs.take(scan, menuBar: menuBar, stamps: stamps)
        return scan
    }

    func sheet(_ id: String = "script") throws -> SpotRun {
        _ = try scanned()
        return try XCTUnwrap(runs.byID[id])
    }

    func allEnded() async throws {
        let text = (try? String(contentsOfFile: path("pids"), encoding: .utf8)) ?? ""
        let pids = text.split(separator: "\n").compactMap { Int32($0) }
        try await wait("the end of each script") { pids.allSatisfy { kill($0, 0) != 0 } }
    }

    func pid(_ name: String) async throws -> Int32 {
        var text = ""
        try await wait("the pid in \(name)") {
            text = (try? String(contentsOfFile: self.path(name), encoding: .utf8)) ?? ""
            return text.hasSuffix("\n")
        }
        return try XCTUnwrap(Int32(text.trimmingCharacters(in: .whitespacesAndNewlines)))
    }

    var untilRelease: String {
        releaseWait(steps: 1500)
    }

    @discardableResult
    func staying(toml: String = "stay = true", head: String = "", frame: String = "item=a\\ntitle=A\\n") throws -> URL {
        try script(toml: toml, """
        trap 'touch "\(path("ended"))"' EXIT
        while IFS= read -r line; do
          printf '%s\\n' "$line" >> '\(path("blocks"))'
          case "$line" in call=*) call=${line#call=} ;; esac
          [ -n "$line" ] || printf 'end=%s\\n\(head)\\n\(frame)---\\n' "$call"
        done
        """)
    }

    func blocks(ids: Bool = false) -> [String] {
        let text = (try? String(contentsOfFile: path("blocks"), encoding: .utf8)) ?? ""
        return text.components(separatedBy: "\n\n").filter { !$0.isEmpty }.map { block in
            ids ? block : block.split(separator: "\n").filter { line in !["call=", "event=", "event.value=", "route=", "setting."].contains { line.hasPrefix($0) } }.joined(separator: "\n")
        }
    }

    func toldSheet() throws -> (sheet: SpotRun, told: () -> [String]) {
        let run = runs.run(for: try XCTUnwrap(SpotsFolder(url: folder).scan().scripts.first))
        var failures: [String] = []
        run.onReport = { if case .toast(let note) = $0, note.kind == .failure, note.fix == nil || note.fix == .failures(run.spot.id) { failures.append(note.words) } }
        return (run, { failures })
    }
}

extension Date {
    static func += (date: inout Date, seconds: TimeInterval) {
        date = date.addingTimeInterval(seconds)
    }
}
