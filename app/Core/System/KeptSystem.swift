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
