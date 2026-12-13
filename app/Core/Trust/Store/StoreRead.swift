import Foundation

struct StoreRead: Sendable {
    let sources: [StoreSource]
    let states: [StoreSource: StoreState]
    let stamps: [RelayStore: Date]
    let shelves: [StorePlace: SearchList<StoreCard>]
    let tookUpdates: Bool
    let offers: [String: String]
}
