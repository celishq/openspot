import Foundation

extension SpotsModel {
    func takeNewCards() {
        guard let panelSeen else { return }
        let next = Set(entries.filter { $0.item == nil && ($0.spot.installDate ?? .distantPast) > panelSeen }.map(\.id)).subtracting(usedCards)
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

    public func settleNewCards() {
        for id in newCards { use(id) }
    }

    func seePanel() {
        let now = runs.now()
        panelSeen = now
        files.keep(panelSeen: now)
        usedCards = []
        takeNewCards()
    }
}
