import Foundation

extension SpotsModel {
    func takeNewCards() {
        guard let gridSeen else { return }
        let next = Set(entries.filter { $0.item == nil && ($0.spot.installDate ?? .distantPast) > gridSeen }.map(\.id)).subtracting(usedCards)
        if next != newCards { newCards = next }
    }

    func use(_ id: String) {
        guard newCards.contains(id) else { return }
        usedCards.insert(id)
        newCards.remove(id)
    }

    func seeGrid() {
        let now = runs.now()
        gridSeen = now
        files.keep(gridSeen: now)
        usedCards = []
        takeNewCards()
    }
}
