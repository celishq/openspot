import Foundation

extension SpotsModel {
    public func offerSlot(_ cell: PanelCell) {
        asOnePress {
            guard arranging == .library, freeCells.contains(cell) else { return }
            let placed = Set(laidPanel().spots.map(\.id))
            let spots = cards
                .filter { arranges($0) && !placed.contains($0.id) }
                .sorted { $0.spot.comesBefore($1.spot) }
                .map { entry in
                    var item = LibraryListItem(id: entry.id, kind: .spot(entry.spot), title: entry.spot.name, line: entry.spot.subtitle ?? "")
                    item.isOffPanel = true
                    item.search = Self.foundItem(entry).searchText
                    return item
                }
            slotOffer = SlotOffer(cell: cell, spots: spots)
        }
    }

    public func searchSlot(_ text: String) {
        asOnePress {
            guard var offer = slotOffer, offer.search(text) else { return }
            slotOffer = offer
        }
    }

    public func stepSlot(by offset: Int) {
        asOnePress {
            guard var offer = slotOffer, offer.step(by: offset) else { return }
            slotOffer = offer
        }
    }

    public func pickSlot(_ id: String? = nil) {
        asOnePress {
            guard let offer = slotOffer, let id = id ?? offer.highlighted else { return }
            slotOffer = nil
            _ = place(id, at: offer.cell)
        }
    }

    public func closeSlot() {
        asOnePress {
            if slotOffer != nil { slotOffer = nil }
        }
    }

    public func showStoreFromSlot() {
        asOnePress {
            slotOffer = nil
            show(tab: .store)
        }
    }

    func pointedSlot(at point: CGPoint?) -> PanelCell? {
        guard arranging == .library, let point else { return nil }
        return freeCells.first { SpotPlacement(index: 0, row: $0.row, column: $0.column, size: .small).rect.contains(point) }
    }
}
