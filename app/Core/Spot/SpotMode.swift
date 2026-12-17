import Foundation

public enum SpotMode: String, CaseIterable, Equatable, Sendable {
    case once
    case stay
    case inline
    case remote

    public var stays: Bool {
        switch self {
        case .stay: true
        case .once, .inline, .remote: false
        }
    }
}
