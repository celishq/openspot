import Foundation

public struct SettingsFacts: Sendable {
    enum Part: Sendable {
        case statuses([MacAccess: AccessStatus])
        case refused([String: [SpotUse: Date]])
        case flags([AppSetting: String])
        case looks([ListedTheme])
        case account(AccountStatus?)
    }

    struct Fresh: Sendable {
        var statuses: [MacAccess: AccessStatus]
        var refused: [String: [SpotUse: Date]] = [:]
        var flags: [AppSetting: String] = [:]
        var looks: [ListedTheme] = []
        var account: AccountStatus?
        var read: Set<MacAccess> = []

        mutating func take(_ part: Part) {
            switch part {
            case .statuses(let found):
                statuses.merge(found) { _, new in new }
                read.formUnion(found.keys)
            case .refused(let found): refused = found
            case .flags(let found): flags = found
            case .looks(let found): looks = found
            case .account(let found): account = found
            }
        }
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
