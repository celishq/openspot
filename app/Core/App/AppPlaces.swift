import Foundation

public struct AppPlaces: Sendable {
    public let environment: [String: String]
    public let home: URL
    nonisolated(unsafe) public let defaults: UserDefaults
    public let trash: @Sendable (URL) throws -> Void
    public let kinds: @Sendable ([String]) -> FileKinds
    public let defaultConfig: URL?
    public let account: AccountStore
    public let secrets: SecretStore
    public let config: ConfigFile
    public let systemKeys: SystemKeys
    public let spots: SpotsFolder
    public let lock: SpotLock
    public let fetch: Fetch
    public let network: StoreNetwork?
    let relayCopies = RelayCopies()
    let configFolder: URL

    public init(
        environment: [String: String],
        home: URL,
        defaults: UserDefaults,
        trash: @escaping @Sendable (URL) throws -> Void = AppPlaces.systemTrash,
        kinds: @escaping @Sendable ([String]) -> FileKinds = { FileKinds.Disk().read($0) },
        defaultConfig: URL? = Bundle.main.url(forResource: "defaults", withExtension: "toml"),
        disk: any ConfigDisk = LocalDisk(),
        fetch: Fetch = Fetch(),
        network: StoreNetwork? = nil
    ) {
        self.fetch = fetch
        self.network = network
        self.environment = environment
        self.home = home
        self.defaults = defaults
        self.trash = trash
        self.kinds = kinds
        self.defaultConfig = defaultConfig
        let own = SpotsFolder.ownConfig(environment: environment)
        configFolder = own ?? SpotsFolder.defaultConfig(home: home)
        account = .standard(own: own)
        secrets = .standard(own: own)
        systemKeys = .standard(home: home)
        config = .standard(in: configFolder, disk: disk)
        spots = .standard(environment: environment, home: home)
        lock = .standard(environment: environment, home: home, network: network, config: config)
    }

    public static func systemTrash(_ url: URL) throws {
        try FileManager.default.trashItem(at: url, resultingItemURL: nil)
    }

    public static var standard: AppPlaces {
        AppPlaces(
            environment: standardEnvironment(ProcessInfo.processInfo.environment),
            home: FileManager.default.homeDirectoryForCurrentUser, defaults: .standard, network: .live
        )
    }

    static func standardEnvironment(
        _ own: [String: String],
        devState: String? = Bundle.main.object(forInfoDictionaryKey: "OpenspotDevState") as? String
    ) -> [String: String] {
        let index = ["OPENSPOT_REGISTRIES": OpenspotServers.of(devState: devState).registry]
        return index.merging(own) { _, own in own }
    }

    public var defaultRegistries: [String] {
        (environment["OPENSPOT_REGISTRIES"] ?? "").split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter(AccountHandle.isDomain)
    }

    public func registries(in config: Config) -> DefaultedList<String> {
        DefaultedList(defaults: defaultRegistries, added: (config.registries ?? []).filter(AccountHandle.isDomain)) { $0 }
    }

    public func readRegistries() -> [HandleRegistry] {
        registries(in: config.read()).all.map {
            HandleRegistry(domain: $0, fetch: Fetch(configuration: fetch.configuration, wait: HandleRegistry.wait))
        }
    }

    public func readDefaultConfig() -> Config {
        guard let defaultConfig, let text = try? String(contentsOf: defaultConfig, encoding: .utf8) else { return Config() }
        return Config(text: text)
    }

    public var log: CallLog {
        CallLog(folder: configFolder.appendingPathComponent("logs", isDirectory: true))
    }

    public func chop(of account: String) -> ChopFolder {
        ChopFolder(url: proofs.chop(of: account))
    }

    public func readAuthors(of proof: SpotProof, staged: Proofs? = nil) -> [Author] {
        proof.authors().map { author in
            let own = chop(of: author.account)
            let chop = FileManager.default.fileExists(atPath: own.url.path) ? own.read() : staged.map { ChopFolder(url: $0.chop(of: author.account)).read() } ?? .plain
            return author.with(chop, isConfirmed: author.handle != nil && knownHandles.read(author.account) == author.handle)
        }
    }

    func readSigner(of spot: Spot) -> String? {
        readProof(of: spot).map { readAuthor(account: $0.author.account, handle: $0.author.handle).name }
    }

    func readProof(of spot: Spot) -> SpotProof? {
        let folder = spot.url.deletingLastPathComponent()
        let installed = SpotProof(installedIn: folder)
        guard let id = installed?.last.spot ?? Manifest(folder: folder).id, let written = SpotPackage.written(at: folder) else { return installed }
        return ([installed].compactMap(\.self) + proofs.read(spot: id)).filter { SpotDigest(Array($0.last.files)).written == written }
            .max { $0.last.event.createdAt < $1.last.event.createdAt } ?? installed
    }

    public func readAuthor(account: String, handle: String?) -> Author {
        Author(account: account, handle: handle, chop: chop(of: account).read(), isConfirmed: handle != nil && knownHandles.read(account) == handle)
    }

    public func refreshHandle(of account: String, handle: String?) async {
        await knownHandles.refresh(account, handle: handle, from: readRegistries(), chains: knownChains)
    }

    public var knownHandles: KnownHandles {
        KnownHandles(url: configFolder.appendingPathComponent(Proofs.accountsName, isDirectory: true))
    }

    public var proofs: Proofs {
        Proofs(url: configFolder)
    }

    public var knownChains: KnownChains {
        KnownChains(url: configFolder, spots: spots.url)
    }

    public func readHandle(of account: String) -> String? {
        let roots = (try? FileManager.default.contentsOfDirectory(atPath: spots.url.path)) ?? []
        let installed = roots.compactMap { SpotProof(installedIn: spots.url.appendingPathComponent($0)) }
        return (installed + proofs.read(of: account))
            .flatMap(\.releases)
            .filter { $0.account == account && $0.handle != nil }
            .max { $0.event.createdAt < $1.event.createdAt }?
            .handle
    }

    public var timers: URL {
        configFolder.appendingPathComponent("timers.json")
    }

    public var schedule: URL {
        configFolder.appendingPathComponent("schedule.json")
    }

    public var displays: URL {
        configFolder.appendingPathComponent("displays.json")
    }

    var clipboard: URL {
        configFolder.appendingPathComponent("Clipboard", isDirectory: true)
    }

    public var themes: URL {
        Self.themes(in: configFolder)
    }

    public var skins: URL {
        Self.skins(in: configFolder)
    }

    public var looks: URL {
        Self.looks(in: configFolder)
    }

    static func themes(in configFolder: URL) -> URL {
        configFolder.appendingPathComponent("themes", isDirectory: true)
    }

    static func skins(in configFolder: URL) -> URL {
        configFolder.appendingPathComponent("skins", isDirectory: true)
    }

    static func looks(in configFolder: URL) -> URL {
        configFolder.appendingPathComponent("looks", isDirectory: true)
    }

    public var playground: URL {
        configFolder.appendingPathComponent("playground", isDirectory: true)
    }

    public var timeline: URL {
        configFolder.appendingPathComponent("timeline", isDirectory: true)
    }

    public var stats: URL {
        configFolder.appendingPathComponent("stats", isDirectory: true)
    }

    public func recent(of id: String) -> [String] {
        defaults.stringArray(forKey: Self.recentKey(id)) ?? []
    }

    public func remember(_ rows: [String], of id: String) {
        defaults.set(rows, forKey: Self.recentKey(id))
    }

    public func readPanelSeen() -> Date? {
        defaults.object(forKey: Self.panelSeenKey) as? Date
    }

    public func keep(panelSeen date: Date) {
        defaults.set(date, forKey: Self.panelSeenKey)
    }

    private static let panelSeenKey = "grid.seen"

    private static func recentKey(_ id: String) -> String {
        "recent.\(id)"
    }
}
