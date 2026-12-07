import Foundation

public enum SettingsTab: Hashable, Sendable {
    case account
    case section(SettingsPage.Section)
    case spots

    public var title: String {
        switch self {
        case .account: "Account"
        case .section(let section): section.title
        case .spots: "Spots"
        }
    }
}

extension SettingsPage {
    public var tab: SettingsTab {
        switch self {
        case .account: .account
        case .top(let section): .section(section)
        case .accessOf: .section(.access)
        case .spotOf: .spots
        }
    }
}
