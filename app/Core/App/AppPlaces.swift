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
    let timelineKey: TimelineKey
    let channels: ChannelStore
    public let config: ConfigFile
    public let systemKeys: SystemKeys
    public let spots: SpotsFolder
    public let lock: SpotLock
    public let fetch: Fetch
    public let network: StoreNetwork?
    public let servers: OpenspotServers
    let relayCopies = RelayCopies()
    let knownReleases = KnownReleases()
    let published = Pulse()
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
        network: StoreNetwork? = nil,
        servers: OpenspotServers = .of()
    ) {
        self.fetch = fetch
        self.servers = servers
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
        timelineKey = .standard(own: own)
        channels = ChannelStore(own: own)
        systemKeys = .standard(home: home)
        config = .standard(in: configFolder, disk: disk)
        spots = .standard(environment: environment, home: home)
        lock = .standard(environment: environment, home: home, network: network, fetch: fetch, account: account, config: config, servers: servers)
    }

    public static func systemTrash(_ url: URL) throws {
        try FileManager.default.trashItem(at: url, resultingItemURL: nil)
    }

    public static var standard: AppPlaces {
        AppPlaces(
            environment: ProcessInfo.processInfo.environment,
            home: FileManager.default.homeDirectoryForCurrentUser, defaults: .standard, network: .live
        )
    }

    public func chosen(in config: Config) -> OpenspotServers {
        servers.chosen(in: config, environment: environment)
    }

    public func registries(in config: Config) -> DefaultedList<String> {
        let defaults = chosen(in: config).registry.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter(AccountHandle.isDomain)
        return DefaultedList(defaults: defaults, added: (config.registries ?? []).filter(AccountHandle.isDomain)) { $0 }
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

    func readTakenKeys(in scan: ScanResult) -> TakenKeys {
        let kept = config.read()
        var scan = scan
        scan.addSettings(in: config, read: kept, defaults: readDefaultConfig().arrangement)
        return TakenKeys(in: scan, by: kept, system: systemKeys.read())
    }

    public var log: CallLog {
        CallLog(folder: configFolder.appendingPathComponent("logs", isDirectory: true))
    }

    public func chop(of account: String) -> ChopFolder {
        ChopFolder(url: proofs.chop(of: account), trash: trash)
    }

    public func readAuthors(of proof: SpotProof, staged: Proofs? = nil) -> [Author] {
        proof.authors().map { author in
            let kept = chop(of: author.account)
            let brought = staged.map { ChopFolder(url: $0.chop(of: author.account)) }.flatMap { $0.isFound() ? $0 : nil }
            let chop = (kept.isOwn() ? kept : brought ?? kept).read()
            return author.with(chop, isConfirmed: author.handle != nil && knownHandles.read(author.account) == author.handle)
        }
    }

    func readProof(of spot: Spot) -> SpotProof? {
        SpotLineage(of: spot.folder, in: proofs).readSigned()
    }

    func readListing(of spot: Spot, by account: String, signed: SpotProof?) -> SpotListing {
        SpotLineage(of: spot.folder, in: proofs).readListing(of: account, named: spot.id, signed: signed)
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

    var checks: URL {
        configFolder.appendingPathComponent("checks", isDirectory: true)
    }

    func check(of folder: String) -> URL {
        checks.appendingPathComponent(SpotID(path: folder).name, isDirectory: true)
    }

    var skills: URL {
        configFolder.appendingPathComponent(Agent.skillsName, isDirectory: true)
    }

    public var timers: URL {
        configFolder.appendingPathComponent("timers.json")
    }

    var openMessages: URL {
        configFolder.appendingPathComponent("open-messages.json")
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

    func floatLook(of id: String) -> FloatLook? {
        (defaults.array(forKey: Self.floatKey(id)) as? [Double]).flatMap(FloatLook.init(kept:))
    }

    func keep(_ look: FloatLook, of id: String) {
        defaults.set(look.kept, forKey: Self.floatKey(id))
    }

    public func readPanelSeen() -> Date? {
        defaults.object(forKey: Self.panelSeenKey) as? Date
    }

    public func keep(panelSeen date: Date) {
        defaults.set(date, forKey: Self.panelSeenKey)
    }

    private static let panelSeenKey = "grid.seen"

    private static func floatKey(_ id: String) -> String {
        "float.\(id)"
    }

    private static func recentKey(_ id: String) -> String {
        "recent.\(id)"
    }
}
