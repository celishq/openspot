import Foundation

public struct SettingsFacts: Sendable {
    let access: AccessFacts
    let spots: SpotStandings
    let rows: SettingRows
    let looks: [ListedTheme]
    let account: AccountStatus?

    init(scan: ScanResult, config: Config, lastUses: [String: [String: Date]], system: SystemFacts, in api: CommandAPI) {
        let scripts = scan.files.filter { $0.id != FaultSpot.fileID }.flatMap(\.spots)
        let loaded = scripts.map { spot in
            SpotStanding(spot, written: KeptCalls.shared.read(spot), statuses: system.statuses, last: lastUses[spot.id] ?? [:], refused: system.refused.map { $0[spot.id] ?? [:] })
        }
        let flags = system.flags.merging(system.unreadFlags(of: api).map { ($0, SettingRow.unreadValue) }) { flag, _ in flag }
        let calls = SettingCalls(places: api.places, caller: nil, app: api.app, secrets: api.places.secrets, channel: nil, mac: api.mac)
        let rows = SettingCalls.appRows(config, flags: flags) + ((try? calls.rows(of: scripts, in: config)) ?? [])
        self.init(accesses: AccessList(statuses: system.statuses, standings: loaded).entries, loaded: loaded, rows: rows, looks: system.looks, account: system.account)
    }

    private init(accesses: [AccessList.Entry], loaded: [SpotStanding], rows: [SettingRow], looks: [ListedTheme], account: AccountStatus?) {
        access = AccessFacts(accesses)
        spots = SpotStandings(loaded: loaded)
        self.rows = SettingRows(rows)
        self.looks = looks
        self.account = account
    }
}
