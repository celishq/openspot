import Foundation

extension SpotsModel {
    func takeNewCards() {
        guard let gridSeen else { return }
        let next = Set(entries.filter { $0.item == nil && ($0.spot.installDate ?? .distantPast) > gridSeen }.map(\.id)).subtracting(usedCards)
        for (id, sheet) in sheets where sheet.isNew != next.contains(id) { sheet.isNew.toggle() }
    }

    var newCards: Set<String> {
        Set(sheets.filter(\.value.isNew).keys)
    }

    public func isNew(_ entry: Entry) -> Bool {
        entry.item == nil && sheets[entry.id]?.isNew == true
    }

    func use(_ id: String) {
        guard let sheet = sheets[id], sheet.isNew else { return }
        usedCards.insert(id)
        sheet.isNew = false
    }

    func seeGrid() {
        let now = runs.now()
        gridSeen = now
        files.keep(gridSeen: now)
        usedCards = []
        takeNewCards()
    }
}
