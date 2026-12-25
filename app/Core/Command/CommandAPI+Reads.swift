import Foundation

extension CommandAPI {
    func spotList() async -> SpotList {
        let config = places.config.read()
        var list = SpotList(folder: places.spots, config: config, defaults: places.readDefaultConfig().arrangement)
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

    func settingRows() async throws -> SettingRows {
        let scan = try places.spots.scan()
        let rows = try await settingCalls.rows(of: nil, config: places.config.read(), scan: scan)
        return SettingRows(rows, taken: places.readTakenKeys(in: scan), spots: Set(scan.scripts.filter(\.isListedInHub).map(\.id)))
    }

    func answer(_ call: any NounCall, as name: String) async -> CommandAnswer {
        let request = CommandRequest(arguments: name.split(separator: " ").map(String.init), folder: places.config.url.deletingLastPathComponent().path, hasStdin: false)
        guard let work = work(for: CommandLineCall(name: name, call: call), request: request) else {
            return CommandAnswer(errors: "openspot cannot do this: \(name)\n", code: 2)
        }
        return await work()
    }

    var settingCalls: SettingCalls {
        SettingCalls(places: places, app: app, secrets: places.secrets, mac: mac)
    }
}
