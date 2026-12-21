import Foundation

public enum ServerPart: String, CaseIterable, Sendable {
    case relay, blossom, handles, api

    private var variable: String? {
        switch self {
        case .relay: "OPENSPOT_RELAY"
        case .blossom: "OPENSPOT_BLOSSOM"
        case .handles: "OPENSPOT_REGISTRIES"
        case .api: nil
        }
    }

    private var role: String {
        switch self {
        case .relay: "the store's relay"
        case .blossom: "the store's Blossom server"
        case .handles: "the handle registries"
        case .api: "the API server"
        }
    }

    func given(in environment: [String: String]) -> String? {
        variable.flatMap { environment[$0] }.flatMap { $0.isEmpty ? nil : $0 }
    }

    public static func line(in environment: [String: String]) -> String? {
        let lines = allCases.compactMap { server in server.given(in: environment).map { "\(server.variable ?? "") sets \(server.role) to \($0)." } }
        return lines.isEmpty ? nil : lines.joined(separator: " ")
    }

    func normalized(_ address: String) -> String? {
        switch self {
        case .relay: ServerAddress.relay(address)
        case .blossom: ServerAddress.web(address)
        case .handles: ServerAddress.domain(address)
        case .api: ServerAddress.web(address).flatMap { text in URL(string: text).flatMap { $0.query == nil ? ServerAddress(url: $0) : nil }.map { _ in text } }
        }
    }

    public func address(in offer: ServerOffer) -> String? {
        switch self {
        case .relay: offer.store?.relay
        case .blossom: offer.store?.blossom
        case .handles: offer.handles
        case .api: offer.api
        }
    }
}
