import Foundation

public enum SpotLevel: String, CaseIterable, Sendable {
    case staysOnYourMac = "stays-on-your-mac"
    case sendsWhatYouGive = "sends-what-you-give"
    case sharesYourData = "shares-your-data"
    case fullAccess = "full-access"

    public var title: String {
        switch self {
        case .staysOnYourMac: "Stays on Your Mac"
        case .sendsWhatYouGive: "Sends Only What You Give It"
        case .sharesYourData: "Shares Your Data"
        case .fullAccess: "Full Access"
        }
    }

    public var symbol: String {
        switch self {
        case .staysOnYourMac: "lock.shield"
        case .sendsWhatYouGive: "paperplane"
        case .sharesYourData: "exclamationmark.triangle"
        case .fullAccess: "exclamationmark.shield.fill"
        }
    }

    public var isMarked: Bool {
        self == .sharesYourData || self == .fullAccess
    }
}
