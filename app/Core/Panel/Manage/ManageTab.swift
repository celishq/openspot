import Foundation

public enum ManageTab: String, CaseIterable, Sendable {
    case settings
    case store

    public var title: String {
        switch self {
        case .settings: "Settings"
        case .store: "Store"
        }
    }
}
