import XCTest
@testable import OpenspotCore

@MainActor
class PanelCase: XCTestCase, FolderCase {
    var folder: URL!
    var defaults: UserDefaults!
    var suite = ""
    var host: FakeHost!
    var model: SpotsModel!
    var callSockets: [CommandSocket] = []
    var storeNetwork: StoreNetwork?

    var stopPause: TimeInterval {
        0.2
    }

    var answerPause: TimeInterval {
        MotionTokens.answerPause
    }

    var motionLength: TimeInterval? {
        nil
    }

    var folderName: String {
        "openspot-panel-case-\(UUID().uuidString)"
    }

    var runClock: RunClock {
        RunClock()
    }

    var configDisk: any ConfigDisk {
        LocalDisk()
    }

    var defaultConfig: URL? {
        Bundle.main.url(forResource: "defaults", withExtension: "toml")
    }

    var trash: @Sendable (URL) throws -> Void {
        AppPlaces.systemTrash
    }

    var environment: [String: String] {
        ["OPENSPOT_SPOTS": spots.path, "OPENSPOT_CONFIG": configFolder.path, "OPENSPOT_CORE": core.path]
    }

    var runEnvironment: [String: String] {
        TestEnvironment.values.merging(["OPENSPOT_CONFIG": configFolder.path, "HOME": homeFolder.path]) { _, new in new }
    }

    override func setUp() async throws {
        folder = try temporaryFolder(named: folderName)
        try FileManager.default.createDirectory(at: spots, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: homeFolder, withIntermediateDirectories: true)
        suite = "openspot-panel-case-\(UUID().uuidString)"
        defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        host = FakeHost()
        try setUpFolder()
        launch()
    }

    func setUpFolder() throws {}

    var storeCopy: URL {
        places().defaultStore(in: Config()).folder
    }

    func keepStore() throws {
        storeNetwork = .test()
        try places().defaultStore(in: Config()).keepEachSpot()
    }

    func places() -> AppPlaces {
        AppPlaces(environment: environment, home: folder, defaults: defaults, trash: trash, defaultConfig: defaultConfig, disk: configDisk, network: storeNetwork, servers: .test)
    }

    func runs(files: AppPlaces) -> SpotRuns {
        let host = host!
        return SpotRuns(environment: runEnvironment, opening: SheetOpening(answerPause: answerPause, motionLength: motionLength), clock: runClock, stopPause: stopPause, prepare: { await host.prepare($0, glyphs: $1) }, timeline: files.timeline)
    }

    func launch() {
        let files = places()
        model = SpotsModel(host: host, files: files, runs: runs(files: files))
        host.model = model
    }

    func relaunch() {
        model.quit()
        launch()
    }

    override func tearDown() async throws {
        callSockets.forEach { $0.close() }
        model.quit()
        SpotTokens.take(SpotTokens.layout.with(columns: SpotTokens.columns))
        defaults.removePersistentDomain(forName: suite)
    }

    func openPanel() async {
        await model.reload()
        showPanel()
    }

    func showPanel() {
        model.isShown = true
        model.panelWillShow()
    }

    func log(_ name: String) -> [String] {
        lines(of: name, keepsBlank: false)
    }

    func takeCalls(mac: Mac = Mac()) {
        listen(CommandAPI(mac: mac, places: model.files, app: ModelApp(model: model), runs: model.runs))
    }

    func callApp(_ arguments: [String]) async throws -> CommandAnswer {
        try await XCTUnwrap(model.runs.api).answer(to: CommandRequest(arguments: arguments, folder: folder.path))
    }

    func listen(_ api: CommandAPI) {
        model.runs.api = api
        callSockets.forEach { $0.close() }
        callSockets = [configFolder, homeFolder.appendingPathComponent(".config/openspot")].compactMap { CommandSocket(folder: $0, api: api) }
    }

    var spots: URL {
        folder.appendingPathComponent("spots", isDirectory: true)
    }

    var homeFolder: URL {
        folder.appendingPathComponent("home", isDirectory: true)
    }

    var configFolder: URL {
        folder.appendingPathComponent("config", isDirectory: true)
    }

    var core: URL {
        folder.appendingPathComponent("core", isDirectory: true)
    }

    let back = ActionKey(name: "[", isCommand: true)
    let forward = ActionKey(name: "]", isCommand: true)
    let escape = ActionKey(name: "escape")
    let toPanel = ActionKey(name: "escape", isCommand: true)

    func script(_ name: String, toml: String, _ body: String) throws {
        try TestSpot(toml: toml, body: "\(body)").write(to: spots.spotFile(name))
        _ = try model.files.config.change { $0.arrangement.set(isOnPanel: true, of: name) }
    }

    var hub: HubBook {
        model.hub
    }

    var titles: [String] {
        model.openItems?.shown.map(\.title) ?? []
    }

    func openList() async throws {
        try script("list", toml: "title = 'List'", """
        page=$(\(TestSpot.input("route")))
        if [ -n "$page" ]; then printf 'item=x\\ntitle=Detail %s\\n' "$page"; else printf 'item=a\\ntitle=A\\naction=route push a\\n'; fi
        """)
        try script("other", toml: "", "printf 'item=o\\ntitle=Other\\n'")
        await openPanel()
        model.press("list")
        try await wait("the open list") { self.model.transition.phase == .open && self.titles == ["A"] }
    }

    func openPage() async throws {
        model.runSelectedItem()
        try await wait("the page") { self.titles == ["Detail a"] }
    }
}
