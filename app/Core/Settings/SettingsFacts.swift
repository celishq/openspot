import Foundation

public struct SettingsFacts: Sendable {
    struct Fresh: Sendable {
        var statuses: [MacAccess: AccessStatus]
        var refused: [String: [SpotUse: Date]] = [:]
        var flags: [AppSetting: String] = [:]
        var looks: [ListedTheme] = []
        var account: AccountStatus?
    }

    let access: AccessFacts
    let spots: SpotStandings
    let rows: SettingRows
    let looks: [ListedTheme]
    let account: AccountStatus?

    init(accesses: [AccessList.Entry], loaded: [SpotStanding], rows: [SettingRow], looks: [ListedTheme], account: AccountStatus?) {
        access = AccessFacts(accesses)
        spots = SpotStandings(loaded: loaded)
        self.rows = SettingRows(rows)
        self.looks = looks
        self.account = account
    }
}
