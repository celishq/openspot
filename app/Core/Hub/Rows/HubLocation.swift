import Foundation

public enum HubLocation: String, CaseIterable, Sendable {
    case yours, openspot

    public var title: String {
        switch self {
        case .yours: "Your Spots"
        case .openspot: "Openspot"
        }
    }
}
