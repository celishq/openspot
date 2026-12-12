import Foundation

public struct SettingsFacts: Sendable {
    let access: AccessFacts
    let spots: SpotStandings
    let rows: SettingRows
    let looks: [ListedTheme]
    let account: AccountStatus?
    let standardStore: String
    let standardRegistries: [String]

    init(_ basis: SettingsBasis, system: SystemFacts, in api: CommandAPI) {
        let (config, lastUses) = (basis.config, basis.lastUses)
        let scripts = basis.scan.files.filter { $0.id != FaultSpot.fileID }.flatMap(\.spots)
        let loaded = scripts.map { spot in
            SpotStanding(spot, statuses: system.statuses, last: lastUses[spot.id] ?? [:], refused: system.refused.map { $0[spot.id] ?? [:] })
        }
        let flags = system.flags.merging(system.unreadFlags(of: api).map { ($0, SettingRow.unreadValue) }) { flag, _ in flag }
        let calls = api.settingCalls
        let rows = ((try? calls.rows(of: [], in: config, flags: flags)) ?? []) + ((try? calls.rows(of: scripts, in: config, flags: nil)) ?? [])
        let store = api.places.relayStore(in: config)
        self.init(accesses: AccessList(statuses: system.statuses, standings: loaded).entries, loaded: loaded, rows: rows, looks: system.looks, account: system.account, standardStore: "\(store.relay.absoluteString) \(store.blossom.absoluteString)", standardRegistries: api.places.standardRegistries)
    }

    private init(accesses: [AccessList.Entry], loaded: [SpotStanding], rows: [SettingRow], looks: [ListedTheme], account: AccountStatus?, standardStore: String, standardRegistries: [String]) {
        access = AccessFacts(accesses)
        spots = SpotStandings(loaded: loaded)
        self.rows = SettingRows(rows)
        self.looks = looks
        self.account = account
        self.standardStore = standardStore
        self.standardRegistries = standardRegistries
    }
}
