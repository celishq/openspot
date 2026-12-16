import Foundation

public struct SettingsFacts: Sendable {
    let access: AccessFacts
    let spots: SpotStandings
    let rows: SettingRows
    let looks: [ListedTheme]
    let account: AccountStatus?
    let listDefaults: [String: [String]]

    init(_ basis: SettingsBasis, system: SystemFacts, in api: CommandAPI) {
        let (config, lastUses) = (basis.config, basis.lastUses)
        let scripts = basis.scan.files.filter { $0.id != FaultSpot.fileID }.flatMap(\.spots)
        let loaded = scripts.map { spot in
            SpotStanding(spot, statuses: system.statuses, last: lastUses[spot.id] ?? [:], refused: system.refused.map { $0[spot.id] ?? [:] })
        }
        let flags = system.flags.merging(system.unreadFlags(of: api).map { ($0, SettingRow.unreadValue) }) { flag, _ in flag }
        let calls = api.settingCalls
        let rows = ((try? calls.rows(of: [], in: config, flags: flags)) ?? []) + ((try? calls.rows(of: scripts, in: config, flags: nil)) ?? [])
        let listDefaults = [AppSetting.registries.rawValue: api.places.registries(in: config).defaults, AppSetting.stores.rawValue: api.places.stores(in: config).defaults.map(\.text)]
        self.init(accesses: AccessList(statuses: system.statuses, standings: loaded).entries, loaded: loaded, rows: SettingRows(rows, system: api.places.systemKeys.read(), spots: Set(SpotStandings(loaded: loaded).all.map(\.id))), looks: system.looks, account: system.account, listDefaults: listDefaults)
    }

    private init(accesses: [AccessList.Entry], loaded: [SpotStanding], rows: SettingRows, looks: [ListedTheme], account: AccountStatus?, listDefaults: [String: [String]]) {
        access = AccessFacts(accesses)
        spots = SpotStandings(loaded: loaded)
        self.rows = rows
        self.looks = looks
        self.account = account
        self.listDefaults = listDefaults
    }
}
