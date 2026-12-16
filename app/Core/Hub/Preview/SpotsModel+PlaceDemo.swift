import Foundation

extension SpotsModel {
    public func previewPlace(_ place: SpotPlace?) {
        asOnePress {
            revealingPane {
                let pointed = place.flatMap { place in hub.picked.map { PointedPlace(spot: $0, place: place) } }
                if pointed != hub.session.pointedPlace { hub.session.pointedPlace = pointed }
                takePanePreview()
            }
        }
    }

    public func pointPlace(_ place: SpotPlace) {
        hub.session.pointer.enter(place, previews: place.hasPreview, shown: hub.session.pointedPlace?.place) { [weak self] in self?.previewPlace($0) }
    }

    public func leavePlace(_ place: SpotPlace) {
        hub.session.pointer.leave(place, shown: hub.session.pointedPlace?.place) { [weak self] in self?.previewPlace($0) }
    }

    func showPlacePreview(_ preview: SpotPlace, of id: String) {
        switch preview {
        case .menuBar: runs.preview(mark: id)
        case .panel, .search, .searchItems, .attachment: placeDemo = placeDemo(of: preview, for: id)
        case .menu, .float: break
        }
    }

    func endPlacePreview(_ preview: SpotPlace) {
        switch preview {
        case .menuBar: runs.preview(mark: nil)
        case .panel, .search, .searchItems, .attachment: if placeDemo != nil { placeDemo = nil }
        case .menu, .float: break
        }
    }

    private func placeDemo(of preview: SpotPlace, for id: String) -> PlaceDemo? {
        guard let entry = card(id: id) else { return nil }
        if preview == .panel { return panelDemo(adding: entry) }
        let typed = { (text: String) in String(text.prefix(SpotTokens.pagePlaceTyped)) }
        guard preview == .searchItems, let first = runsByID[id]?.list.shown.first else {
            if preview == .attachment { return PlaceDemo(query: "", rows: [], placements: [], chip: entry.spot.attachmentLook ?? .symbol(AttachmentChip.loadingSymbol)) }
            return laidDemo(query: typed(entry.spot.name), rows: [entry])
        }
        let query = typed(first.title)
        let items = (runsByID[id]?.list.shown ?? []).filter { $0.title.localizedCaseInsensitiveContains(query) }.prefix(SpotTokens.pagePlaceItems)
        return laidDemo(query: query, rows: items.map { Entry(spot: entry.spot, item: $0) })
    }

    private func panelDemo(adding entry: Entry) -> PlaceDemo? {
        guard !visible.contains(where: { $0.id == entry.id }), let added = addition(of: entry, at: firstFreeCell) else { return nil }
        let spots = added.others + [entry]
        return PlaceDemo(query: "", rows: added.laid.map { spots[$0.index] }, placements: added.laid, chip: nil)
    }

    private func laidDemo(query: String, rows: [Entry]) -> PlaceDemo {
        PlaceDemo(query: query, rows: rows, placements: panel.list(rows.map(searchSize)), chip: nil)
    }
}
