import Foundation

extension SpotsModel {
    func takeNewCards() {
        guard let panelSeen else { return }
        let next = Set(entries.filter { $0.item == nil && ($0.spot.installDate ?? .distantPast) > panelSeen }.map(\.id)).subtracting(usedCards)
        for (id, run) in runsByID where run.isNew != next.contains(id) { run.isNew.toggle() }
    }

    var newCards: Set<String> {
        Set(runsByID.filter(\.value.isNew).keys)
    }

    public func isNew(_ entry: Entry) -> Bool {
        entry.item == nil && runsByID[entry.id]?.isNew == true
    }

    func use(_ id: String) {
        guard let run = runsByID[id], run.isNew else { return }
        usedCards.insert(id)
        run.isNew = false
    }

    public func settleNewCards() {
        for id in newCards { use(id) }
    }

    func seePanel() {
        let now = runs.clock.now()
        panelSeen = now
        files.keep(panelSeen: now)
        usedCards = []
        takeNewCards()
    }
}
