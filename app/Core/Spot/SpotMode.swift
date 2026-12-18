import Foundation

public enum SpotMode: String, CaseIterable, Equatable, Sendable {
    case once
    case stay
    case inline
    case portal

    public var stays: Bool {
        switch self {
        case .stay: true
        case .once, .inline, .portal: false
        }
    }
}
