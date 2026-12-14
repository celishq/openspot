import Foundation

public struct StoreNetwork: Sendable {
    public let relay: @Sendable (URL) -> Relay
    public let blobs: @Sendable (URL) -> BlobServer

    public init(relay: @escaping @Sendable (URL) -> Relay, blobs: @escaping @Sendable (URL) -> BlobServer) {
        self.relay = relay
        self.blobs = blobs
    }

    public static let live = StoreNetwork(relay: { NostrRelay(url: $0) }, blobs: { Blossom(url: $0) })
}
