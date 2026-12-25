import Foundation

public struct HubOverview: Equatable, Sendable {
    public private(set) var needsYou: [HubListItem] = []
    public private(set) var updates: [HubListItem] = []
    public private(set) var picks: [HubListItem] = []

    init() {}

    init(own: [HubListItem], store: [HubListItem]) {
        needsYou = own.filter(\.needsYou)
        updates = own.filter(\.hasUpdate)
        picks = HubShelf.featured(of: store)
    }

    public var isEmpty: Bool {
        needsYou.isEmpty && updates.isEmpty && picks.isEmpty
    }
}
