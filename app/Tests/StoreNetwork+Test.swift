import Foundation
@testable import OpenspotCore

extension StoreNetwork {
    static func test() -> StoreNetwork {
        let (relay, server) = (FakeRelay(), FakeBlobServer())
        return StoreNetwork(relay: { _ in relay }, blobs: { _ in server })
    }
}
