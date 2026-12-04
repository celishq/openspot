import Foundation

public enum HandleCheck: Equatable, Sendable {
    case invalid
    case free(String)
    case taken(String)
    case unknown(String)

    public var canCreate: Bool {
        switch self {
        case .free, .unknown: true
        case .invalid, .taken: false
        }
    }

    public var line: String {
        switch self {
        case .invalid: "3 to 20 of a–z, 0–9, - and _."
        case .free(let handle): "\(handle) is free."
        case .taken(let handle): "\(handle) is taken. Pick another handle."
        case .unknown(let handle): "Openspot can't check \(handle) now. It claims it once it can."
        }
    }

    public var tone: String {
        switch self {
        case .free: "good"
        case .taken: "bad"
        case .invalid, .unknown: "quiet"
        }
    }
}
