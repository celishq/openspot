import Foundation

public struct StoreNetwork: Sendable {
    public let relay: @Sendable (URL) -> Relay
    public let blobs: @Sendable (URL) -> BlobServer
    public let isOffline: Bool

    public init(relay: @escaping @Sendable (URL) -> Relay, blobs: @escaping @Sendable (URL) -> BlobServer, isOffline: Bool = false) {
        self.relay = relay
        self.blobs = blobs
        self.isOffline = isOffline
    }

    public static let live = StoreNetwork(relay: { NostrRelay(url: $0) }, blobs: { Blossom(url: $0) })
    public static let offline = StoreNetwork(relay: { _ in NoNetwork() }, blobs: { _ in NoNetwork() }, isOffline: true)
}
