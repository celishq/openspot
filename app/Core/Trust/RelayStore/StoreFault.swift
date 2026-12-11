import Foundation

public enum StoreFault: LocalizedError, Equatable, Sendable {
    case unreachable(String)
    case refused(String)
    case rejected(host: String, message: String)
    case other(String)

    public init(_ error: Error) {
        self = error as? StoreFault ?? .other((error as? SpotError)?.reason ?? error.localizedDescription)
    }

    public var errorDescription: String? {
        switch self {
        case .unreachable(let words), .refused(let words), .other(let words): words
        case .rejected(let host, let message): "\(host) refused it: \(message)."
        }
    }
}
