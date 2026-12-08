import Foundation

public enum ManageTab: String, CaseIterable, Sendable {
    case settings
    case about

    public var title: String {
        switch self {
        case .settings: "Settings"
        case .about: "About"
        }
    }

    public var symbol: String {
        switch self {
        case .settings: "gearshape"
        case .about: "info.circle"
        }
    }
}
