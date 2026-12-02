import Foundation

struct StoreRead: Sendable {
    let sources: [StoreSource]
    let states: [StoreSource: StoreState]
    let shelves: [StorePlace: StoreShelf]
    let tookUpdates: Bool
}
