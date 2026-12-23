import Foundation

public enum SpotLevel: String, CaseIterable, Sendable {
    case seesWhatYouGive = "sees-what-you-give"
    case staysOnYourMac = "stays-on-your-mac"
    case sharesYourData = "shares-your-data"
    case fullAccess = "full-access"

    public var title: String {
        switch self {
        case .seesWhatYouGive: "Sees Only What You Give It"
        case .staysOnYourMac: "Stays on Your Mac"
        case .sharesYourData: "Shares Your Data"
        case .fullAccess: "Full Access"
        }
    }

    public var symbol: String {
        switch self {
        case .seesWhatYouGive: "eye.slash"
        case .staysOnYourMac: "lock.shield"
        case .sharesYourData: "exclamationmark.triangle"
        case .fullAccess: "exclamationmark.shield.fill"
        }
    }

    public var isMarked: Bool {
        self == .sharesYourData || self == .fullAccess
    }
}
