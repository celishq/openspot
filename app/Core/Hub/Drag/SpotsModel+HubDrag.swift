import Foundation

extension SpotsModel {
    public func dragItem(_ id: String, to point: CGPoint, from start: CGPoint? = nil) {
        guard isHubOpen, resize == nil, letGo != id else { return }
        if drag?.id != id {
            guard let (drag, carry) = lifted(id, at: start ?? point, from: start.flatMap { source(of: id, at: $0) }) else { return }
            if !hub.isPaneShown { showPane(true) }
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

    func cardFit(of item: HubListItem, tileWidth: CGFloat) -> CardFit? {
        item.cardSize(with: samples(of: item.id)?.card).map { CardFit(size: $0, tileWidth: tileWidth) }
    }

    public func hubCard(atWindow point: CGPoint) -> String? {
        guard let id = hubRow(atWindow: point), let card = tile(of: id)?.rect, card.contains(hub.panelPoint(of: point)) else { return nil }
        return id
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

    private func lifted(_ id: String, at start: CGPoint, from source: CardSource?) -> (SpotDrag, SpotCarry)? {
        guard let item = hub.items.first(where: { $0.id == id }) else { return nil }
        if item.isYours || item.isInstalled {
            guard let entry = self.card(id: id), arranges(entry) else { return nil }
            let carry = SpotCarry(entry: entry, size: entry.size, look: nil, at: start, of: source)
            if let index = visible.firstIndex(where: { $0.id == id }) {
                return (SpotDrag(id: id, origin: .list, index: index, placements: placements, panel: panel, choices: sizes(of: entry)), carry)
            }
            return (SpotDrag(guest: id, origin: .list, size: entry.size, placements: placements, panel: panel, choices: sizes(of: entry)), carry)
        }
        guard case .store(let spot) = item.kind, !hub.proposals.contains { $0.item == id }, !hub.isInstalling(id) else { return nil }
        let entry = Entry(spot: spot, run: nil)
        let carry = SpotCarry(entry: entry, size: entry.size, look: sampleCard(of: spot, id: id).state, at: start, of: source)
        return (SpotDrag(guest: id, origin: .store, size: entry.size, placements: placements, panel: panel, choices: sizes(of: entry)), carry)
    }

    private func source(of id: String, at start: CGPoint) -> CardSource? {
        let tile = tile(of: id)
        if tile?.rect.contains(start) == true { return tile }
        if let card = detailsCard(of: id), card.rect.contains(start) { return card }
        return tile
    }

    func place(of source: CardSource, id: String) -> CardSource? {
        source.isInDetails ? detailsCard(of: id) : tile(of: id)
    }

    private func tile(of id: String) -> CardSource? {
        guard hub.shownLayout == .grid, let item = hub.items.first(where: { $0.id == id }), let tile = hub.frame(inWindowOf: id) else { return nil }
        guard let fit = cardFit(of: item, tileWidth: tile.width) else { return nil }
        return CardSource(rect: hub.panelRect(of: fit.rect.offsetBy(dx: tile.minX, dy: tile.minY)), scale: fit.scale, isInDetails: false)
    }

    private func detailsCard(of id: String) -> CardSource? {
        guard let card = hub.detailsCard, card.id == id else { return nil }
        return CardSource(rect: hub.panelRect(of: card.rect), scale: 1, isInDetails: true)
    }

    private func inPanel(_ point: CGPoint) -> CGPoint {
        let origin = panelOrigin(scrollOffset: panelScroll)
        return CGPoint(x: point.x - origin.x, y: point.y - origin.y)
    }

    private func cell(at point: CGPoint, for drag: SpotDrag) -> PanelCell? {
        guard let carry else { return nil }
        let inPanel = inPanel(point)
        let bounds = CGRect(x: 0, y: 0, width: panel.width, height: panel.height)
        guard bounds.contains(inPanel) else { return nil }
        return panel.cell(near: carry.corner(at: inPanel), for: drag.start)
    }
}
