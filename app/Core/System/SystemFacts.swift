import Foundation

struct SystemFacts: Sendable {
    var statuses: [MacAccess: AccessStatus] = [:]
    var refused: [String: [SpotUse: Date]]?
    var flags: [AppSetting: String] = [:]
    var looks: [ListedTheme] = []
    var account: AccountStatus?

    var read: Set<MacAccess> {
        Set(statuses.keys)
    }

    mutating func take(_ fact: SystemFact) {
        switch fact {
        case .statuses(let found): statuses.merge(found) { _, new in new }
        case .refused(let found): refused = found
        case .flags(let found): flags = found
        case .looks(let found): looks = found
        case .account(let found): account = found
        }
    }
}
