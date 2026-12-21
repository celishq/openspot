import Foundation

public enum ServerCheck: Equatable, Sendable {
    case answered(ServerOffer)
    case unknown(URL)
    case silent(URL)

    static let byteLimit = 64 << 10
    static let wait: TimeInterval = 5

    public var answers: Bool {
        if case .answered = self { true } else { false }
    }

    public var offer: ServerOffer? {
        if case .answered(let offer) = self { offer } else { nil }
    }

    public func remark(of address: String) -> Remark {
        switch self {
        case .answered: Remark("\(address) answers", symbol: "checkmark.circle.fill", tone: .good)
        case .unknown: Remark("\(address) answers, but doesn't say what it offers. Type its addresses below.", symbol: "exclamationmark.triangle.fill", tone: .warn)
        case .silent(let url): Remark("Nothing answers at \(url.absoluteString). Is the server running?", symbol: "xmark.circle.fill", tone: .bad)
        }
    }

    @concurrent
    public static func read(_ address: ServerAddress, through fetch: Fetch) async -> ServerCheck {
        let session = fetch.session()
        defer { session.finishTasksAndInvalidate() }
        switch await fetch.waiting(wait).answer(address.file.absoluteString, method: "GET", headers: [:], body: nil, in: session, limit: byteLimit) {
        case .answered(200, _, _, let body): return ServerOffer(file: Data(body.utf8)).map(ServerCheck.answered) ?? .unknown(address.url)
        case .answered: return .unknown(address.url)
        case .failed: return .silent(address.url)
        }
    }
}
