import Foundation

public struct ManageOverview: Equatable, Sendable {
    public private(set) var needsYou: [ManageItem] = []
    public private(set) var updates: [ManageItem] = []
    public private(set) var picks: [ManageItem] = []

    init() {}

    init(installed: [ManageItem], store: [ManageItem]) {
        needsYou = installed.filter(\.needsYou)
        updates = installed.filter(\.hasUpdate)
        picks = ManageShelf.featured(of: store)
    }

    public var isEmpty: Bool {
        needsYou.isEmpty && updates.isEmpty && picks.isEmpty
    }
}
