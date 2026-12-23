import Foundation

public struct OpenspotServers: Equatable, Sendable {
    public let store: StoreAddress
    public let registry: String
    public let api: String

    public static let production = OpenspotServers(store: StoreAddress(relay: "wss://relay.openspot.sh", blossom: "https://blossom.openspot.sh"), registry: "openspot.sh", api: "https://api.openspot.sh")
    public static let local = OpenspotServers(store: StoreAddress(relay: "ws://localhost:8787", blossom: "http://localhost:8788"), registry: "localhost:8789", api: "http://localhost:8792")

    public static func of(
        devState: String? = Bundle.main.object(forInfoDictionaryKey: "OpenspotDevState") as? String,
        choice: String? = Bundle.main.object(forInfoDictionaryKey: "OpenspotServers") as? String
    ) -> OpenspotServers {
        switch choice {
        case "production": production
        case "local": local
        default: (devState ?? "").isEmpty ? production : local
        }
    }

    public func chosen(in config: Config, environment: [String: String]) -> OpenspotServers {
        let store = config.defaultStore ?? store
        return OpenspotServers(
            store: StoreAddress(relay: ServerVariable.relay.given(in: environment) ?? store.relay, blossom: ServerVariable.blossom.given(in: environment) ?? store.blossom),
            registry: ServerVariable.registries.given(in: environment) ?? registry,
            api: config.channelsServer ?? api
        )
    }
}
