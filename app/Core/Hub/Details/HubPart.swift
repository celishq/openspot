import Foundation

public enum HubPart: Hashable, Sendable {
    case stage
    case title
    case banner
    case settings
    case openIt
    case hidden
    case permissions
    case facts
    case about

    public static let ofSpot: [HubPart] = [.stage, .title, .banner, .settings, .openIt, .hidden, .permissions, .about]
    public static let ofStore: [HubPart] = [.stage, .title, .facts, .about]
}
