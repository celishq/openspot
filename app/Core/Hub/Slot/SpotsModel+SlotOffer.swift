import Foundation

extension SpotsModel {
    public func offerSlot(_ cell: PanelCell) {
        asOnePress {
            guard isHubOpen, openRows.freeCells.contains(cell) else { return }
            let placed = Set(placedCards().map(\.id))
            let spots = cards
                .filter { arranges($0) && !placed.contains($0.id) }
                .sorted { $0.spot.comesBefore($1.spot) }
                .map { entry in
                    var item = HubListItem(id: entry.id, kind: .spot(entry.spot), title: entry.spot.name, line: entry.spot.subtitle ?? "")
                    item.panel = .off
                    item.search = Self.foundItem(entry).searchText
                    return item
                }
            hub.session.slotOffer = SlotOffer(cell: cell, spots: spots)
        }
    }

    public func searchSlot(_ text: String) {
        asOnePress {
            guard var offer = hub.session.slotOffer, offer.search(text) else { return }
            hub.session.slotOffer = offer
        }
    }

    public func stepSlot(by offset: Int) {
        asOnePress {
            guard var offer = hub.session.slotOffer, offer.step(by: offset) else { return }
            hub.session.slotOffer = offer
        }
    }

    public func pickSlot(_ id: String? = nil) {
        asOnePress {
            guard let offer = hub.session.slotOffer, let id = id ?? offer.highlighted else { return }
            hub.session.slotOffer = nil
            add(id, at: offer.cell)
        }
    }

    public func closeSlot() {
        asOnePress {
            if hub.session.slotOffer != nil { hub.session.slotOffer = nil }
        }
    }

    public func showStoreFromSlot() {
        asOnePress {
            hub.session.slotOffer = nil
            show(tab: .store)
        }
    }

    public var showsSlots: Bool {
        drag != nil || hub.session.isPanelPointed || hub.session.slotOffer != nil
    }

    func pointedSlot(at point: CGPoint?) -> PanelCell? {
        guard isHubOpen, let point else { return nil }
        return openRows.freeCells.first { $0.rect.contains(point) }
    }
}
