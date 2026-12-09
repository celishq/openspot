import Foundation

public struct SlotOffer: Equatable, Sendable {
    public let cell: PanelCell
    public private(set) var query = ""
    public private(set) var choices: [ManageItem]
    private let list: SearchList<ManageItem>

    init(cell: PanelCell, spots: [ManageItem]) {
        self.cell = cell
        choices = spots
        list = SearchList(spots) { $0.search ?? SearchText(title: $0.title) }
    }

    public var note: String? {
        list.all.isEmpty ? "Every spot is on your panel" : nil
    }

    mutating func search(_ text: String) -> Bool {
        guard text != query else { return false }
        query = text
        let words = SearchQuery(text: text)
        choices = text.trimmingCharacters(in: .whitespaces).isEmpty ? list.all : list.matching(words)
        return true
    }
}
