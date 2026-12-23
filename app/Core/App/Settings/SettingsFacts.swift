import Foundation

public struct SettingsFacts: Sendable {
    let access: AccessFacts
    let spots: SpotStandings
    let rows: SettingRows
    let looks: [ListedTheme]
    let account: AccountStatus?
    let listDefaults: [String: [SettingsListEntry]]

    init(_ basis: SettingsBasis, system: SystemFacts, in api: CommandAPI) {
        let (config, lastUses) = (basis.config, basis.lastUses)
        let scripts = basis.scan.files.filter { $0.id != FaultSpot.fileID }.flatMap(\.spots)
        let loaded = scripts.map { spot in
            SpotStanding(spot, statuses: system.statuses, last: lastUses[spot.id] ?? [:], refused: system.refused.map { $0[spot.id] ?? [:] })
        }
        let flags = system.flags.merging(system.unreadFlags(of: api).map { ($0, SettingRow.unreadValue) }) { flag, _ in flag }
        let calls = api.settingCalls
        let rows = ((try? calls.rows(of: [], in: config, flags: flags)) ?? []) + ((try? calls.rows(of: scripts, in: config, flags: nil)) ?? [])
        let (places, environment) = (api.places, api.places.environment)
        let listDefaults = [
            AppSetting.registries.rawValue: places.registries(in: config).defaults.map { SettingsListEntry(text: $0, isDefault: true, setBy: ServerVariable.line(of: [.registries], in: environment)) },
            AppSetting.stores.rawValue: places.stores(in: config).defaults.map { SettingsListEntry(text: $0.text, isDefault: true, setBy: ServerVariable.line(of: [.relay, .blossom], in: environment)) },
            AppSetting.channelsServer.rawValue: [SettingsListEntry(text: places.servers.api, isDefault: true)]
        ]
        self.init(accesses: AccessList(statuses: system.statuses, standings: loaded).entries, loaded: loaded, rows: SettingRows(rows, system: api.places.systemKeys.read(), spots: Set(SpotStandings(loaded: loaded).all.map(\.id))), looks: system.looks, account: system.account, listDefaults: listDefaults)
    }

    var shownRows: [SettingRow] {
        let listed = Set(spots.all.map(\.id))
        return rows.all.filter { $0.isOfApp || $0.kind == .key || listed.contains($0.spot) }
    }

    private init(accesses: [AccessList.Entry], loaded: [SpotStanding], rows: SettingRows, looks: [ListedTheme], account: AccountStatus?, listDefaults: [String: [SettingsListEntry]]) {
        access = AccessFacts(accesses)
        spots = SpotStandings(loaded: loaded)
        self.rows = rows
        self.looks = looks
        self.account = account
        self.listDefaults = listDefaults
    }
}
