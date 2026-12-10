import Foundation

extension SpotsModel {
    public func offerSlot(_ cell: PanelCell) {
        asOnePress {
            guard isLibraryOpen, freeCells.contains(cell) else { return }
            let placed = Set(laidPanel().spots.map(\.id))
            let spots = cards
                .filter { arranges($0) && !placed.contains($0.id) }
                .sorted { $0.spot.comesBefore($1.spot) }
                .map { entry in
                    var item = LibraryListItem(id: entry.id, kind: .spot(entry.spot), title: entry.spot.name, line: entry.spot.subtitle ?? "")
                    item.panel = .off
                    item.search = Self.foundItem(entry).searchText
                    return item
                }
            library.session.slotOffer = SlotOffer(cell: cell, spots: spots)
        }
    }

    public func searchSlot(_ text: String) {
        asOnePress {
            guard var offer = library.session.slotOffer, offer.search(text) else { return }
            library.session.slotOffer = offer
        }
    }

    public func stepSlot(by offset: Int) {
        asOnePress {
            guard var offer = library.session.slotOffer, offer.step(by: offset) else { return }
            library.session.slotOffer = offer
        }
    }

    public func pickSlot(_ id: String? = nil) {
        asOnePress {
            guard let offer = library.session.slotOffer, let id = id ?? offer.highlighted else { return }
            library.session.slotOffer = nil
            _ = place(id, at: offer.cell)
        }
    }

    public func closeSlot() {
        asOnePress {
            if library.session.slotOffer != nil { library.session.slotOffer = nil }
        }
    }

    public func showStoreFromSlot() {
        asOnePress {
            library.session.slotOffer = nil
            show(tab: .store)
        }
    }

    func pointedSlot(at point: CGPoint?) -> PanelCell? {
        guard isLibraryOpen, let point else { return nil }
        return freeCells.first { $0.rect.contains(point) }
    }
}
