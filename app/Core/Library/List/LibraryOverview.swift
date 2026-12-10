import Foundation

public struct LibraryOverview: Equatable, Sendable {
    public private(set) var needsYou: [LibraryListItem] = []
    public private(set) var updates: [LibraryListItem] = []
    public private(set) var picks: [LibraryListItem] = []

    init() {}

    init(installed: [LibraryListItem], store: [LibraryListItem]) {
        needsYou = installed.filter(\.needsYou)
        updates = installed.filter(\.hasUpdate)
        picks = LibraryShelf.featured(of: store)
    }

    public var isEmpty: Bool {
        needsYou.isEmpty && updates.isEmpty && picks.isEmpty
    }
}
