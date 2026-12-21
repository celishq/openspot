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

    public func chosen(in config: Config, environment: [String: String] = [:]) -> OpenspotServers {
        let address = { (server: OpenspotServer) in server.given(in: environment) ?? config.address(of: server) ?? server.address(in: self) }
        return OpenspotServers(store: StoreAddress(relay: address(.relay), blossom: address(.blossom)), registry: address(.registry), api: address(.api))
    }

    var hasLocalAPI: Bool {
        URL(string: api).flatMap(Server.init(url:)).map { Self.isLocal($0.host) } ?? false
    }

    func reached(_ url: URL) -> URL {
        let address = url.absoluteString
        guard address.hasPrefix(Self.production.api + "/"), let reached = URL(string: api + address.dropFirst(Self.production.api.count)) else { return url }
        return reached
    }

    static func isLocal(_ host: String) -> Bool {
        let parts = host.split(separator: ":", omittingEmptySubsequences: false)
        return parts.count == 2 && parts[0] == "localhost" && !parts[1].isEmpty && parts[1].allSatisfy { $0.isASCII && $0.isNumber }
    }
}
