import Foundation

extension CommandAPI {
    func spotList() async -> SpotList {
        let config = places.config.read()
        var list = SpotList(folder: places.spots, config: config)
        (list.statuses, list.apps) = await access.read(from: mac, browsers: config.browsers)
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

    func freshSettingsFacts() async -> SettingsFacts.Fresh {
        let config = places.config.read()
        let statuses = await access.read(from: mac, browsers: config.browsers).statuses
        let refused = Stats(days: await StatsLog.days(StatsLog.keptDays, runs: runs, stats: places.stats), spot: nil).refused
        let flags: [AppSetting: Bool?] = [.slow: await app?.slowMotion(nil) ?? nil, .login: mac.login()?.isOn(), .link: mac.link()?.isOn]
        let themes = ThemeFolder(config: places.config, builtIn: mac.theme)
        return SettingsFacts.Fresh(
            statuses: statuses, refused: refused,
            flags: flags.compactMapValues { $0.map(String.init) }.merging([.theme: themes.readInUse()]) { flag, _ in flag },
            looks: ThemeCall.listed(themes), account: try? (account ?? Account(store: places.account, allows: { _ in false })).status()
        )
    }

    func settingsFacts(of scan: ScanResult, config: Config, fresh: SettingsFacts.Fresh) -> SettingsFacts {
        let scripts = scan.files.filter { $0.id != FaultSpot.fileID }.flatMap(\.spots)
        let lastUses = runs?.usage.lastUses ?? [:]
        let loaded = scripts.map { spot in
            SpotStanding(spot, written: KeptCalls.shared.read(spot), statuses: fresh.statuses, last: lastUses[spot.id] ?? [:], refused: fresh.refused[spot.id] ?? [:])
        }
        let rows = SettingCalls.appRows(config, flags: fresh.flags) + ((try? settingCalls.rows(of: scripts, in: config)) ?? [])
        return SettingsFacts(accesses: AccessList(statuses: fresh.statuses, standings: loaded).entries, loaded: loaded, rows: rows, looks: fresh.looks, account: fresh.account)
    }

    private var settingCalls: SettingCalls {
        SettingCalls(places: places, caller: nil, app: app, secrets: places.secrets, channel: nil, mac: mac)
    }
}
