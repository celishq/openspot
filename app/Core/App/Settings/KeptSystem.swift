import Foundation

final class KeptSystem: @unchecked Sendable {
    private let lock = NSLock()
    private var kept = SystemFacts()
    private var answers: [MacAccess: AccessStatus] = [:]
    private var changed: (@Sendable (Set<MacAccess>) -> Void)?

    func onChange(_ hear: @escaping @Sendable (Set<MacAccess>) -> Void) {
        lock.withLock { changed = hear }
    }

    var facts: SystemFacts {
        lock.withLock { kept }
    }

    var statuses: [MacAccess: AccessStatus] {
        lock.withLock { kept.statuses }
    }

    @discardableResult
    func take(_ fact: SystemFact) -> SystemFact {
        let (moved, hear) = lock.withLock {
            var moved = Set<MacAccess>()
            if case .statuses(let found) = fact {
                moved = Set(found.filter { access, status in kept.statuses[access].map { $0 != status } ?? false }.keys)
            }
            kept.take(fact)
            return (moved, changed)
        }
        if !moved.isEmpty { hear?(moved) }
        return fact
    }

    func take(_ answer: AccessStatus, of access: MacAccess) {
        lock.withLock { answers[access] = answer }
    }

    func reads(_ scope: SystemFacts.Scope, in api: CommandAPI) -> [@Sendable () async -> SystemFact] {
        let accesses: [@Sendable () async -> SystemFact] = MacAccess.allCases.filter { $0 != .automation }.map { access in
            { [self] in .statuses(await read([access], from: api.mac, browsers: [])) }
        }
        let automation: @Sendable () async -> SystemFact = { [self] in .statuses(await read([.automation], from: api.mac, browsers: api.places.config.read().browsers)) }
        let flags: @Sendable () async -> SystemFact = { [self] in take(.flags(await api.settingCalls.readFlags())) }
        guard scope == .all else { return accesses + [automation, flags] }
        return accesses + [
            automation,
            flags,
            { [self] in await readRefused(in: api) },
            { [self] in take(.looks(ThemeCommand.listed(ThemeFolder(config: api.places.config, builtIn: api.mac.theme)))) },
            { [self] in take(.account(try? (api.account ?? Account(store: api.places.account, allows: { _ in false })).status())) }
        ]
    }

    @discardableResult
    func readRefused(in api: CommandAPI) async -> SystemFact {
        let runs = api.runs
        return take(.refused(Stats(days: await StatsLog.days(StatsLog.keptDays, runs: runs?.usage.keepsDays == true ? runs : nil, stats: api.places.stats), spot: nil).refused))
    }

    func read(from mac: Mac, browsers: [Browser]) async -> (statuses: [MacAccess: AccessStatus], apps: [TextBlock]) {
        guard let reads = mac.reads else { return (await read(MacAccess.allCases, from: mac, apps: []), []) }
        let source = ReadSources(mac: reads)
        let apps = await source.access(browsers: browsers)
        return (await read(MacAccess.allCases, from: mac, apps: source.counted(apps, browsers: browsers)), apps)
    }

    @discardableResult
    func read(_ accesses: [MacAccess], from mac: Mac, browsers: [Browser]) async -> [MacAccess: AccessStatus] {
        var apps: [TextBlock] = []
        if accesses.contains(.automation), let reads = mac.reads {
            let source = ReadSources(mac: reads)
            apps = source.counted(await source.access(browsers: browsers), browsers: browsers)
        }
        return await read(accesses, from: mac, apps: apps)
    }

    private func read(_ accesses: [MacAccess], from mac: Mac, apps: [TextBlock]) async -> [MacAccess: AccessStatus] {
        let automation = apps.compactMap { $0.value("access").flatMap(AccessStatus.init) }
        var read: [MacAccess: AccessStatus] = [:]
        for access in accesses {
            read[access] = switch access {
            case .automation: Self.joined(automation)
            case .accessibility: mac.reads?.accessibility(asks: false) ?? .unknown
            default: answered(await mac.accesses?.status(of: access) ?? .unknown, of: access)
            }
        }
        take(.statuses(read))
        return read
    }

    private func answered(_ status: AccessStatus, of access: MacAccess) -> AccessStatus {
        guard status == .unasked else { return status }
        return lock.withLock { answers[access] } ?? status
    }

    private static func joined(_ apps: [AccessStatus]) -> AccessStatus {
        [.denied, .unasked, .allowed].first(where: apps.contains) ?? .unknown
    }
}
