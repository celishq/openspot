import Foundation

final class KeptSystem: @unchecked Sendable {
    private let lock = NSLock()
    private var kept = SystemFacts()

    var facts: SystemFacts {
        lock.withLock { kept }
    }

    var statuses: [MacAccess: AccessStatus] {
        lock.withLock { kept.statuses }
    }

    @discardableResult
    func take(_ fact: SystemFact) -> SystemFact {
        lock.withLock { kept.take(fact) }
        return fact
    }

    func reads(_ scope: SystemFacts.Scope, in api: CommandAPI) -> [@Sendable () async -> SystemFact] {
        let accesses: [@Sendable () async -> SystemFact] = MacAccess.allCases.filter { $0 != .automation }.map { access in
            { [self] in .statuses(await read([access], from: api.mac, browsers: [])) }
        }
        let automation: @Sendable () async -> SystemFact = { [self] in .statuses(await read([.automation], from: api.mac, browsers: api.places.config.read().browsers)) }
        let flags: @Sendable () async -> SystemFact = { [self] in take(.flags(await readFlags(in: api))) }
        guard scope == .all else { return accesses + [automation, flags] }
        return accesses + [
            automation,
            flags,
            { [self] in await readRefused(in: api) },
            { [self] in take(.looks(ThemeCall.listed(ThemeFolder(config: api.places.config, builtIn: api.mac.theme)))) },
            { [self] in take(.account(try? (api.account ?? Account(store: api.places.account, allows: { _ in false })).status())) }
        ]
    }

    @discardableResult
    func readRefused(in api: CommandAPI) async -> SystemFact {
        take(.refused(Stats(days: await StatsLog.days(StatsLog.keptDays, runs: api.runs, stats: api.places.stats), spot: nil).refused))
    }

    func readFlags(in api: CommandAPI) async -> [AppSetting: String] {
        let flags: [AppSetting: Bool?] = [.slow: await api.app?.slowMotion(nil) ?? nil, .login: api.mac.login()?.isOn(), .link: api.mac.link()?.isOn]
        let theme = ThemeFolder(config: api.places.config, builtIn: api.mac.theme).readInUse()
        return flags.compactMapValues { $0.map(String.init) }.merging([.theme: theme]) { flag, _ in flag }
    }

    func read(from mac: Mac, browsers: [Browser]) async -> (statuses: [MacAccess: AccessStatus], apps: [TextBlock]) {
        var apps: [TextBlock] = []
        if let reads = mac.reads { apps = await ReadSources(mac: reads).access(browsers: browsers) }
        return (await read(MacAccess.allCases, from: mac, apps: apps), apps)
    }

    @discardableResult
    func read(_ accesses: [MacAccess], from mac: Mac, browsers: [Browser]) async -> [MacAccess: AccessStatus] {
        var apps: [TextBlock] = []
        if accesses.contains(.automation), let reads = mac.reads { apps = await ReadSources(mac: reads).access(browsers: browsers) }
        return await read(accesses, from: mac, apps: apps)
    }

    private func read(_ accesses: [MacAccess], from mac: Mac, apps: [TextBlock]) async -> [MacAccess: AccessStatus] {
        let automation = apps.filter { $0.value("app") != ReadSources.accessibility }.compactMap { $0.value("access").flatMap(AccessStatus.init) }
        var read: [MacAccess: AccessStatus] = [:]
        for access in accesses {
            read[access] = switch access {
            case .automation: Self.joined(automation)
            case .accessibility: mac.reads?.accessibility(asks: false) ?? .unknown
            default: await mac.accesses?.status(of: access) ?? .unknown
            }
        }
        take(.statuses(read))
        return read
    }

    private static func joined(_ apps: [AccessStatus]) -> AccessStatus {
        [.denied, .unasked, .allowed].first(where: apps.contains) ?? .unknown
    }
}
