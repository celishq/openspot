import Foundation

extension SpotsModel {
    public func dragItem(_ id: String, to point: CGPoint, from start: CGPoint? = nil) {
        guard isHubOpen, resize == nil, letGo != id else { return }
        if drag?.id != id {
            guard let (drag, carry) = lifted(id, at: start ?? point, from: detailsCard(of: id).flatMap { card in start.map(card.contains) == true ? card : nil }) else { return }
            if !hub.pane.isShown { showPane(true) }
            pickUp(drag, as: carry, at: carry.corner(at: point))
        }
        guard let drag, let carry else { return }
        let cell = cell(at: point, for: drag)
        bring(to: carry.corner(at: point), isOverPanel: cell != nil, isScaled: cell != nil)
        follow(cell ?? drag.home, of: drag)
    }

    public func samples(of id: String) -> SpotSamples? {
        hubStore?.samples[id]
    }

    public func sampleCard(of spot: Spot, id: String) -> SampleCard {
        (samples(of: id) ?? SpotSamples([], spot: spot)).card
    }

    public func dropItem(at point: CGPoint) {
        asOnePress {
            letGo = nil
            guard let drag else { return }
            let cell = isHubOpen ? cell(at: point, for: drag) : nil
            drop(drag, at: cell)
            if cell != nil { self.point(at: .panel(inPanel(point))) }
        }
    }

    private func lifted(_ id: String, at start: CGPoint, from source: CGRect?) -> (SpotDrag, SpotCarry)? {
        guard let item = hub.items.first(where: { $0.id == id }) else { return nil }
        if item.own != nil || item.offered?.isInstalled == true {
            guard let entry = self.card(id: id), arranges(entry) else { return nil }
            let carry = SpotCarry(entry: entry, size: entry.ownSize, look: nil, at: start, of: source)
            if let index = visible.firstIndex(where: { $0.id == id }) {
                return (SpotDrag(id: id, origin: .list, index: index, placements: placements, panel: panel, choices: sizes(of: entry)), carry)
            }
            return (SpotDrag(guest: id, origin: .list, size: entry.ownSize, placements: placements, panel: panel, choices: sizes(of: entry)), carry)
        }
        guard let spot = item.offered?.spot, !hub.proposals.contains { $0.item == id }, !hub.isInstalling(id) else { return nil }
        let entry = Entry(spot: spot, run: nil)
        let carry = SpotCarry(entry: entry, size: entry.ownSize, look: sampleCard(of: spot, id: id).state, at: start, of: source)
        return (SpotDrag(guest: id, origin: .store, size: entry.ownSize, placements: placements, panel: panel, choices: sizes(of: entry)), carry)
    }

    func detailsCard(of id: String) -> CGRect? {
        guard let card = hub.detailsCard, card.id == id else { return nil }
        return hub.pane.panelRect(of: card.rect)
    }

    private func cell(at point: CGPoint, for drag: SpotDrag) -> PanelCell? {
        guard let carry else { return nil }
        let inPanel = inPanel(point)
        guard drag.openRows.bounds.contains(inPanel) else { return nil }
        return drag.openRows.cell(near: carry.corner(at: inPanel), for: drag.start)
    }
}
