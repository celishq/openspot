import Foundation

public struct HubOverview: Equatable, Sendable {
    public private(set) var needsYou: [HubListItem] = []
    public private(set) var updates: [HubListItem] = []
    public private(set) var picks: [HubListItem] = []

    init() {}

    init(installed: [HubListItem], store: [HubListItem]) {
        needsYou = installed.filter(\.needsYou)
        updates = installed.filter(\.hasUpdate)
        picks = HubShelf.featured(of: store)
    }

    public var isEmpty: Bool {
        needsYou.isEmpty && updates.isEmpty && picks.isEmpty
    }
}
