import Foundation

public struct SlotOffer: Equatable, Sendable {
    public let cell: PanelCell
    public private(set) var query = ""
    public private(set) var choices: [LibraryListItem]
    public private(set) var highlighted: String?
    private let list: SearchList<LibraryListItem>

    init(cell: PanelCell, spots: [LibraryListItem]) {
        self.cell = cell
        choices = spots
        highlighted = spots.first?.id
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
        highlighted = choices.first?.id
        return true
    }

    mutating func step(by offset: Int) -> Bool {
        guard !choices.isEmpty else { return false }
        let index = choices.firstIndex { $0.id == highlighted } ?? 0
        let id = choices[min(max(index + offset, 0), choices.count - 1)].id
        guard id != highlighted else { return false }
        highlighted = id
        return true
    }
}
