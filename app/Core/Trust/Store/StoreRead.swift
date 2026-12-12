import Foundation

struct StoreRead: Sendable {
    let sources: [StoreSource]
    let states: [StoreSource: StoreState]
    let shelves: [StorePlace: SearchList<StoreCard>]
    let tookUpdates: Bool
    let offers: [String: String]
}
