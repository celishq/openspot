import Foundation

enum SystemFact: Sendable {
    case statuses([MacAccess: AccessStatus])
    case refused([String: [SpotUse: Date]])
    case flags([AppSetting: String])
    case looks([ListedTheme])
    case account(AccountStatus?)
}
