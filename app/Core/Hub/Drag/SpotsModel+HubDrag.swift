import Foundation

extension SpotsModel {
    public func dragItem(_ id: String, to point: CGPoint, from start: CGPoint? = nil) {
        guard isHubOpen, resize == nil, letGo != id else { return }
        if drag?.id != id {
            guard let (drag, carry) = lifted(id, at: start ?? point, isHeld: start != nil) else { return }
            if !hub.isPaneShown { showPane(true) }
            pickUp(drag, as: carry, at: carry.corner(at: point)) { hub.session.lift(id) }
        }
        guard let drag, let carry else { return }
        let cell = cell(at: point, for: drag)
        bring(to: carry.corner(at: point), isOverPanel: cell != nil, isScaled: cell != nil)
        follow(cell ?? drag.home, of: drag)
    }

    public func samples(of id: String) -> SpotSamples? {
        hubStore?.samples[id]
    }

    public func storeCard(of spot: Spot, id: String) -> SampleCard {
        (samples(of: id) ?? SpotSamples([], spot: spot)).card
    }

    public func stageFit(of item: HubListItem, in box: CGSize) -> CardFit? {
        item.cardSize(with: samples(of: item.id)?.card).map { CardFit(size: $0, onStage: box) }
    }

    public func hubCard(atWindow point: CGPoint) -> String? {
        guard let id = hubRow(atWindow: point), let (_, card) = source(of: id), card.contains(hub.panelPoint(of: point)) else { return nil }
        return id
    }

    public func dropItem(at point: CGPoint) {
        asOnePress {
            letGo = nil
            guard let drag else { return }
            drop(drag, at: isHubOpen ? cell(at: point, for: drag) : nil)
        }
    }

    private func lifted(_ id: String, at start: CGPoint, isHeld: Bool) -> (SpotDrag, SpotCarry)? {
        guard let item = hub.items.first(where: { $0.id == id }) else { return nil }
        let (fit, card) = isHeld ? source(of: id).map { ($0, $1) } ?? (nil, nil) : (nil, nil)
        let scale = fit?.scale ?? 1
        if item.isYours || item.isInstalled {
            guard let entry = self.card(id: id), arranges(entry) else { return nil }
            let carry = SpotCarry(entry: entry, size: entry.size, face: nil, at: start, of: card, scale: scale)
            if let index = visible.firstIndex(where: { $0.id == id }) {
                return (SpotDrag(id: id, origin: .list, index: index, placements: placements, panel: panel, choices: sizes(of: entry)), carry)
            }
            return (SpotDrag(guest: id, origin: .list, size: entry.size, placements: placements, panel: panel, choices: sizes(of: entry)), carry)
        }
        guard case .store(let spot) = item.kind else { return nil }
        let entry = Entry(spot: spot, run: nil)
        let carry = SpotCarry(entry: entry, size: entry.size, face: samples(of: id)?.face ?? .empty, at: start, of: card, scale: scale)
        return (SpotDrag(guest: id, origin: .store, size: entry.size, placements: placements, panel: panel, choices: SpotSize.all), carry)
    }

    private func source(of id: String) -> (CardFit, CGRect)? {
        guard hub.shownLayout == .icon, let item = hub.items.first(where: { $0.id == id }), let tile = hub.rect(ofRow: id) else { return nil }
        guard let fit = stageFit(of: item, in: CGSize(width: tile.width, height: SpotTokens.hubStage(width: tile.width))) else { return nil }
        let source = fit.rect.offsetBy(dx: tile.minX, dy: tile.minY)
        let scale = hub.scale
        return (fit, CGRect(x: source.minX / scale, y: source.minY / scale, width: source.width / scale, height: source.height / scale))
    }

    private func cell(at point: CGPoint, for drag: SpotDrag) -> PanelCell? {
        guard let carry else { return nil }
        let origin = panelOrigin(scrollOffset: panelScroll)
        let inPanel = CGPoint(x: point.x - origin.x, y: point.y - origin.y)
        let bounds = CGRect(x: 0, y: 0, width: panel.width, height: panel.height)
        guard bounds.contains(inPanel) else { return nil }
        return panel.cell(near: carry.corner(at: inPanel), for: drag.start)
    }
}
