import Foundation

public enum OpenspotServer: String, CaseIterable, Sendable {
    case relay, blossom, registry, api

    var setting: AppSetting {
        switch self {
        case .relay: .relayServer
        case .blossom: .blossomServer
        case .registry: .registryServer
        case .api: .apiServer
        }
    }

    func given(in environment: [String: String]) -> String? {
        let name: String? = switch self {
        case .relay: "OPENSPOT_RELAY"
        case .blossom: "OPENSPOT_BLOSSOM"
        case .registry: "OPENSPOT_REGISTRIES"
        case .api: nil
        }
        return name.flatMap { environment[$0] }.flatMap { $0.isEmpty ? nil : $0 }
    }

    func takes(_ address: String) -> Bool {
        switch self {
        case .relay: StoreAddress.isURL(address, schemes: ["ws", "wss"])
        case .blossom: StoreAddress.isURL(address, schemes: ["http", "https"])
        case .registry: AccountHandle.isDomain(address)
        case .api: !address.hasSuffix("/") && URL(string: address).flatMap { $0.query == nil ? Server(url: $0) : nil } != nil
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
