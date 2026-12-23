import XCTest
@testable import OpenspotCore

@MainActor
class BuiltInCase: XCTestCase {
    final class MacSettings: @unchecked Sendable {
        var copied: [String] = []
        var opened: [URL] = []
        var files: [String] = []
    }

    var root: URL!
    var spots: URL!
    var core: URL!
    var tools: URL!
    let app = FakeRunningApp()
    private(set) var runs: SpotRuns!
    private(set) var places: AppPlaces!
    private(set) var api: CommandAPI!
    let mac = MacSettings()
    let reads = FakeReads()
    let accesses = FakeAccesses()
    let clipboard = FakeClipboard()
    private var sockets: [CommandSocket] = []

    var file: ConfigFile {
        ConfigFile(url: root.appendingPathComponent("config.toml"))
    }

    var repoSpots: URL {
        Repo.root.appendingPathComponent("core")
    }

    var guide: URL {
        root.appendingPathComponent("DOCS.md")
    }

    func fake(_ name: String, _ body: String) throws {
        try "#!/bin/sh\n\(body)\n".writeScript(to: tools.appendingPathComponent(name))
    }

    func countPrograms() throws -> () -> [String] {
        let log = root.appendingPathComponent("programs")
        let real = tools.appendingPathComponent("openspot-real")
        try FileManager.default.moveItem(at: tools.appendingPathComponent("openspot"), to: real)
        try fake("openspot", "echo \"openspot $*\" >> '\(log.path)'\nexec '\(real.path)' \"$@\"")
        try fake("jq", "echo jq >> '\(log.path)'\nexec /usr/bin/jq \"$@\"")
        return { ((try? String(contentsOf: log, encoding: .utf8)) ?? "").split(separator: "\n").map(String.init) }
    }

    func recordEffects() throws -> () -> [String] {
        let log = root.appendingPathComponent("effects")
        let app = tools.appendingPathComponent("openspot-app")
        try FileManager.default.moveItem(at: tools.appendingPathComponent("openspot"), to: app)
        try fake("openspot", "[ \"$1\" != route ] || '\(app.path)' help route \"$2\" >/dev/null || exit 2\ncase \"$1 $2\" in notify\\ * | select\\ * | route\\ * | 'spot open') echo \"$*\" >> '\(log.path)'; exit 0 ;; esac\nexec '\(app.path)' \"$@\"")
        return { ((try? String(contentsOf: log, encoding: .utf8)) ?? "").split(separator: "\n").map(String.init) }
    }

    nonisolated override func invokeTest() {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("bi-\(UUID().uuidString.prefix(8))")
        let environment = ProcessInfo.processInfo.environment.merging([
            "PATH": root.appendingPathComponent("tools").path + ":/usr/bin:/bin",
            "HOME": root.appendingPathComponent("home").path,
            "OPENSPOT_CONFIG": root.path,
            "OPENSPOT_SPOTS": root.appendingPathComponent("spots").path,
            "OPENSPOT_CORE": root.appendingPathComponent("core").path
        ]) { _, new in new }
        TestEnvironment.$values.withValue(environment) { TestEnvironment.$callers.withValue(SpotCallers()) { super.invokeTest() } }
    }

    override func setUp() async throws {
        root = URL(fileURLWithPath: try XCTUnwrap(TestEnvironment.values["OPENSPOT_CONFIG"]))
        root = try XCTUnwrap(root.lastPathComponent.hasPrefix("bi-") ? root : nil, "the environment of the case did not reach setUp")
        spots = root.appendingPathComponent("spots")
        core = root.appendingPathComponent("core")
        tools = root.appendingPathComponent("tools")
        runs = SpotRuns(environment: TestEnvironment.values, log: CallLog(folder: root.appendingPathComponent("logs")), stats: root.appendingPathComponent("stats"), callers: TestEnvironment.callers, timeline: root.appendingPathComponent("timeline"))
        for folder in [spots!, core!, tools!, root.appendingPathComponent("home")] {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        }
        try BuiltClient.copy(to: tools.appendingPathComponent("openspot"))
        places = .test(TestEnvironment.values, trash: { try FileManager.default.removeItem(at: $0) })
        api = CommandAPI(mac: Mac(calendar: FakeCalendar(), reminders: FakeReminders(), clipboard: clipboard, apps: reads, reads: reads, accesses: accesses, guide: guide, theme: repoSpots.deletingLastPathComponent().appendingPathComponent("app/Themes/openspot.theme/theme.toml"), openText: { [mac] in mac.opened.append($0) }, openFiles: { [mac] in mac.files.append("open " + $0.map(\.path).joined(separator: " ")) }, revealFiles: { [mac] in mac.files.append("reveal " + $0.map(\.path).joined(separator: " ")) }), places: places, app: app, runs: runs)
        sockets = [root, root.appendingPathComponent("home/.config/openspot")].compactMap { CommandSocket(folder: $0, api: api) }
    }

    override func tearDown() async throws {
        sockets.forEach { $0.close() }
        try? FileManager.default.removeItem(at: root)
    }

    func spot(_ name: String) throws -> Spot {
        let place = SpotsFolder(url: root.appendingPathComponent("none"), core: repoSpots)
        return try XCTUnwrap(try place.scan().scripts.first { $0.id == "openspot/\(name)" })
    }

    func script(_ name: String, _ toml: String) throws {
        try "#!/bin/sh\n".writeScript(to: spots.spotFile((name as NSString).deletingPathExtension), toml: toml)
    }
}
