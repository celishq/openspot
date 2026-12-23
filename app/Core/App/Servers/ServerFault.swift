import Foundation

public enum ServerFault: LocalizedError, Equatable, Sendable {
    case unreachable(String)
    case refused(String)
    case rejected(host: String, message: String)
    case other(String)

    static let noNetwork = ServerFault.unreachable("Openspot has no network here, so it can't reach the store.")

    public init(_ error: Error) {
        self = error as? ServerFault ?? .other((error as? SpotError)?.reason ?? error.localizedDescription)
    }

    public var errorDescription: String? {
        switch self {
        case .unreachable(let words), .refused(let words), .other(let words): words
        case .rejected(let host, let message): "\(host) refused it: \(message)."
        }
    }
}
