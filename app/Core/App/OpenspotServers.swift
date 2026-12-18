import Foundation

public struct OpenspotServers: Equatable, Sendable {
    public let store: StoreAddress
    public let registry: String
    public let server: String

    public static let production = OpenspotServers(store: StoreAddress(relay: "wss://relay.openspot.sh", blossom: "https://blossom.openspot.sh"), registry: "openspot.sh", server: "https://spots.openspot.sh")
    public static let local = OpenspotServers(store: StoreAddress(relay: "ws://localhost:8787", blossom: "http://localhost:8788"), registry: "localhost:8789", server: "http://localhost:8792")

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

    static func isLocal(_ host: String) -> Bool {
        let parts = host.split(separator: ":", omittingEmptySubsequences: false)
        return parts.count == 2 && parts[0] == "localhost" && !parts[1].isEmpty && parts[1].allSatisfy { $0.isASCII && $0.isNumber }
    }
}
