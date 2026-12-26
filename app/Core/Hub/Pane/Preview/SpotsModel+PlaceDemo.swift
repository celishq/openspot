import Foundation

extension SpotsModel {
    public func previewPlace(_ place: SpotPlace?) {
        preview(place.map(PointedPlace.Row.place))
    }

    public func previewAlias() {
        preview(.alias)
    }

    private func preview(_ row: PointedPlace.Row?) {
        asOnePress {
            revealingPane {
                let pointed = row.flatMap { row in hub.pageItem.map { PointedPlace(spot: $0.id, row: row) } }
                if pointed != hub.session.pointedPlace { hub.session.pointedPlace = pointed }
                takePanePreview()
            }
        }
    }

    public func pointPlace(_ place: SpotPlace) {
        hub.session.pointer.enter(.place(place), previews: place.hasPreview, shown: hub.session.pointedPlace?.row) { [weak self] in self?.preview($0) }
    }

    public func leavePlace(_ place: SpotPlace) {
        hub.session.pointer.leave(.place(place), shown: hub.session.pointedPlace?.row) { [weak self] in self?.preview($0) }
    }

    public func pointAlias() {
        hub.session.pointer.enter(.alias, shown: hub.session.pointedPlace?.row) { [weak self] in self?.preview($0) }
    }

    public func leaveAlias() {
        hub.session.pointer.leave(.alias, shown: hub.session.pointedPlace?.row) { [weak self] in self?.preview($0) }
    }

    func isFound(_ id: String) -> Bool {
        found(SearchRow(spot: id, title: id)) != nil
    }

    func aliasDemo(of word: String?, for id: String) -> PlaceDemo? {
        guard let entry = card(id: id) else { return nil }
        var demo = laidDemo(query: word ?? "Alias", rows: [entry])
        demo.isPlaceholder = word == nil
        return demo
    }

    func showPlacePreview(_ preview: SpotPlace, of id: String) {
        switch preview {
        case .menuBar: runs.preview(mark: id)
        case .panel, .search, .searchItems, .attachment: placeDemo = placeDemo(of: preview, for: id)
        case .menu, .float, .desktop: break
        }
    }

    func endPlacePreview(_ preview: SpotPlace) {
        switch preview {
        case .menuBar: runs.preview(mark: nil)
        case .panel, .search, .searchItems, .attachment: if placeDemo != nil { placeDemo = nil }
        case .menu, .float, .desktop: break
        }
    }

    private func placeDemo(of preview: SpotPlace, for id: String) -> PlaceDemo? {
        guard let entry = card(id: id) else { return nil }
        if preview == .panel { return panelDemo(adding: entry) }
        let typed = { (text: String) in String(text.prefix(SpotTokens.pagePlaceTyped)) }
        guard preview == .searchItems, let first = runsByID[id]?.list.shown.first else {
            if preview == .attachment { return PlaceDemo(query: "", rows: [], placements: [], chip: entry.spot.attachmentIcon ?? .symbol(AttachmentChip.loadingSymbol)) }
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
