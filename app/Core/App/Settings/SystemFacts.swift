import Foundation

public struct SystemFacts: Sendable {
    public enum Scope: Sendable {
        case all, outside
    }

    var statuses: [MacAccess: AccessStatus] = [:]
    var refused: [String: [SpotUse: Date]]?
    var flags: [AppSetting: String] = [:]
    var looks: [ListedTheme] = []
    var account: AccountStatus?

    var read: Set<MacAccess> {
        Set(statuses.keys)
    }

    func unreadFlags(of api: CommandAPI) -> Set<AppSetting> {
        let known: [AppSetting: Bool] = [.slow: api.app != nil, .login: api.mac.login() != nil, .link: api.mac.link() != nil, .agentSkill: api.mac.skill() != nil, .theme: true]
        return Set(known.filter { $0.value && flags[$0.key] == nil }.keys)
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
