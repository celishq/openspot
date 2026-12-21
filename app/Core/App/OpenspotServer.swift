import Foundation

public enum OpenspotServer: String, CaseIterable, Sendable {
    case relay, blossom, registry, api

    var key: String {
        switch self {
        case .relay: "relay-server"
        case .blossom: "blossom-server"
        case .registry: "registry-server"
        case .api: "api-server"
        }
    }

    private var variable: String? {
        switch self {
        case .relay: "OPENSPOT_RELAY"
        case .blossom: "OPENSPOT_BLOSSOM"
        case .registry: "OPENSPOT_REGISTRIES"
        case .api: nil
        }
    }

    private var role: String {
        switch self {
        case .relay: "the store's relay"
        case .blossom: "the store's Blossom server"
        case .registry: "the handle registries"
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
        case .registry: ServerAddress.domain(address)
        case .api: ServerAddress.web(address).flatMap { URL(string: $0).flatMap { $0.query == nil ? Server(url: $0) : nil } == nil ? nil : $0 }
        }
    }

    var kind: String {
        switch self {
        case .relay: "a relay address"
        case .blossom: "a Blossom address"
        case .registry: "the domain of a handle registry"
        case .api: "an https address, or an http address on localhost"
        }
    }

    var example: String {
        switch self {
        case .relay: "wss://relay.example.com"
        case .blossom: "https://blossom.example.com"
        case .registry: "example.com"
        case .api: "https://api.example.com"
        }
    }

    public func address(in servers: OpenspotServers) -> String {
        switch self {
        case .relay: servers.store.relay
        case .blossom: servers.store.blossom
        case .registry: servers.registry
        case .api: servers.api
        }
    }
}
