import Foundation

extension SpotsModel {
    public func previewPlace(_ place: SpotPlace?) {
        asOnePress { revealingPane { showPlace(place) } }
    }

    func showPlace(_ place: SpotPlace?) {
        guard arranging == .full, let place = place ?? restingPlace, let preview = PlacePreview(place), let id = previewedSpot else { return endPlacePreview() }
        guard previewedPlace?.spot != id || previewedPlace?.preview != preview else { return }
        endPlacePreview()
        previewedPlace = (id, preview)
        switch preview {
        case .menuBarIcon: runs.preview(mark: id)
        case .floatOutline: floatOutline = id
        case .search, .searchItems, .field: placeDemo = placeDemo(of: preview, for: id)
        case .contextMenu: takePagePreview()
        }
    }

    func endPlacePreview() {
        guard previewedPlace != nil else { return }
        previewedPlace = nil
        runs.preview(mark: nil)
        if floatOutline != nil { floatOutline = nil }
        if placeDemo != nil { placeDemo = nil }
        takePagePreview()
    }

    private var restingPlace: SpotPlace? {
        manage.pickedItem?.isInSearch == true ? .search : nil
    }

    private var previewedSpot: String? {
        guard case .spot? = manage.pickedItem?.kind else { return nil }
        return manage.picked
    }

    private func placeDemo(of preview: PlacePreview, for id: String) -> PlaceDemo? {
        guard let entry = card(id: id) else { return nil }
        let typed = { (text: String) in String(text.prefix(SpotTokens.settingsPlaceTyped)) }
        guard preview == .searchItems, let first = runsByID[id]?.list.shown.first else {
            if preview == .field { return PlaceDemo(query: "", rows: [], placements: [], chip: entry.spot.attachmentLook ?? .symbol(AttachmentChip.loadingSymbol)) }
            return laidDemo(query: typed(entry.spot.name), rows: [entry])
        }
        let query = typed(first.title)
        let items = (runsByID[id]?.list.shown ?? []).filter { $0.title.localizedCaseInsensitiveContains(query) }.prefix(SpotTokens.settingsPlaceItems)
        return laidDemo(query: query, rows: items.map { Entry(spot: entry.spot, item: $0) })
    }

    private func laidDemo(query: String, rows: [Entry]) -> PlaceDemo {
        PlaceDemo(query: query, rows: rows, placements: panel.list(rows.map(searchSize)), chip: nil)
    }
}
