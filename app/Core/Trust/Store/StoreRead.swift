import Foundation

struct StoreRead: Sendable {
    let sources: [StoreSource]
    let states: [StoreSource: StoreState]
    let marks: StoreMarks
    let shelves: [StorePlace: SearchList<StoreCard>]
    let tookUpdates: Bool
    let offers: [String: String]
}
