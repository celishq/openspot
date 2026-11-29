import Foundation

struct StoreRead: Sendable {
    let sources: [StoreSource]
    let states: [StoreSource: StoreState]
    let cards: [StorePlace: [StoreCard]]
    let tookUpdates: Bool
}
