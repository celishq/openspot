import Foundation

struct TakingItem: Equatable, Sendable {
    let item: SpotItem
    let name: [[UInt32]]

    init?(_ item: SpotItem) {
        guard item.takesText else { return nil }
        self.item = item
        name = TypedLine.words(of: item.title).map(\.letters)
    }
}
