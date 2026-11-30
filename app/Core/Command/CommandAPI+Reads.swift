import Foundation

extension CommandAPI {
    func spotList() async -> SpotList {
        let config = places.config.read()
        var list = SpotList(folder: places.spots, config: config)
        (list.statuses, list.apps) = await system.read(from: mac, browsers: config.browsers)
        list.lastUses = runs?.usage.lastUses ?? StatsLog.readLastUses(in: places.stats)
        list.refused = Stats(days: await StatsLog.days(StatsLog.keptDays, runs: runs, stats: places.stats), spot: nil).refused
        list.allowed = (try? places.lock.entries()) ?? []
        return list
    }

    func accessList() async throws -> (list: AccessList, apps: [TextBlock]) {
        let list = await spotList()
        return (AccessList(statuses: list.statuses, standings: try list.loaded()), list.apps)
    }

    func settingRows() async throws -> [SettingRow] {
        try await settingCalls.rows(of: nil)
    }

    func answer(_ call: any NounCall, as name: String) async -> CommandAnswer {
        let request = CommandRequest(arguments: name.split(separator: " ").map(String.init), folder: places.config.url.deletingLastPathComponent().path, isPiped: false)
        guard let work = work(for: CommandLineCall(name: name, call: call), request: request, input: { "" }) else {
            return CommandAnswer(errors: "openspot cannot do this: \(name)\n", code: 2)
        }
        return await work()
    }

    func macReads() -> [@Sendable () async -> SystemFact] {
        accessReads() + [flagsRead]
    }

    private func accessReads() -> [@Sendable () async -> SystemFact] {
        let accesses: [@Sendable () async -> SystemFact] = MacAccess.allCases.filter { $0 != .automation }.map { access in
            { [self] in .statuses(await system.read([access], from: mac, browsers: [])) }
        }
        return accesses + [{ [self] in .statuses(await system.read([.automation], from: mac, browsers: places.config.read().browsers)) }]
    }

    func settingsReads() -> [@Sendable () async -> SystemFact] {
        accessReads() + [
            { [self] in await readRefused() },
            flagsRead,
            { [self] in system.take(.looks(ThemeCall.listed(ThemeFolder(config: places.config, builtIn: mac.theme)))) },
            { [self] in system.take(.account(try? (account ?? Account(store: places.account, allows: { _ in false })).status())) }
        ]
    }

    @discardableResult
    func readRefused() async -> SystemFact {
        system.take(.refused(Stats(days: await StatsLog.days(StatsLog.keptDays, runs: runs, stats: places.stats), spot: nil).refused))
    }

    private var flagsRead: @Sendable () async -> SystemFact {
        { [self] in
            let flags: [AppSetting: Bool?] = [.slow: await app?.slowMotion(nil) ?? nil, .login: mac.login()?.isOn(), .link: mac.link()?.isOn]
            let theme = ThemeFolder(config: places.config, builtIn: mac.theme).readInUse()
            return system.take(.flags(flags.compactMapValues { $0.map(String.init) }.merging([.theme: theme]) { flag, _ in flag }))
        }
    }

    func unreadFlags(in fresh: SystemFacts) -> Set<AppSetting> {
        let known: [AppSetting: Bool] = [.slow: app != nil, .login: mac.login() != nil, .link: mac.link() != nil, .theme: true]
        return Set(known.filter { $0.value && fresh.flags[$0.key] == nil }.keys)
    }

    func settingsFacts(of scan: ScanResult, config: Config, lastUses: [String: [String: Date]], fresh: SystemFacts) -> SettingsFacts {
        let scripts = scan.files.filter { $0.id != FaultSpot.fileID }.flatMap(\.spots)
        let loaded = scripts.map { spot in
            SpotStanding(spot, written: KeptCalls.shared.read(spot), statuses: fresh.statuses, last: lastUses[spot.id] ?? [:], refused: fresh.refused.map { $0[spot.id] ?? [:] })
        }
        let flags = fresh.flags.merging(unreadFlags(in: fresh).map { ($0, SettingRow.unreadValue) }) { flag, _ in flag }
        let rows = SettingCalls.appRows(config, flags: flags) + ((try? settingCalls.rows(of: scripts, in: config)) ?? [])
        return SettingsFacts(accesses: AccessList(statuses: fresh.statuses, standings: loaded).entries, loaded: loaded, rows: rows, looks: fresh.looks, account: fresh.account)
    }

    private var settingCalls: SettingCalls {
        SettingCalls(places: places, caller: nil, app: app, secrets: places.secrets, channel: nil, mac: mac)
    }
}
