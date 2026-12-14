import Foundation

extension SpotsModel {
    public func preview(_ look: ListedTheme?) {
        asOnePress {
            revealingPane {
                hub.session.pointedLook = shownPage == .look ? look : nil
                takePanePreview()
            }
        }
    }

    public func showDemo(of type: Thing.ContentType) {
        asOnePress {
            revealingPane {
                guard type != demoType else { return }
                demoType = type
                takePanePreview()
            }
        }
    }

    public func previewPlace(_ place: SpotPlace?) {
        asOnePress {
            revealingPane {
                hub.session.pointedPlace = place.flatMap { place in hub.picked.map { ($0, place) } }
                takePanePreview()
            }
        }
    }

    public func pointPlace(_ place: SpotPlace) {
        hub.session.enteredPlace = place
        point(at: place == .float ? nil : place)
    }

    public func leavePlace(_ place: SpotPlace) {
        guard hub.session.enteredPlace == place else { return }
        hub.session.enteredPlace = nil
        point(at: nil)
    }

    private func point(at place: SpotPlace?) {
        let session = hub.session
        guard place != session.pointedRow else { return session.hover.cancel() }
        guard session.pointedRow == nil || place == nil else {
            session.hover.cancel()
            return previewPlace(place)
        }
        session.hover.after(.seconds(MotionTokens.hoverIntent)) { [weak self] in self?.previewPlace(place) }
    }

    func revealingPane(_ act: () -> Void) {
        let before = panePreview
        act()
        takePick()
        guard isHubOpen, !hub.isPaneShown, panePreview != before, panePreview?.isInPane == true else { return }
        showPane(true)
    }

    var shownPage: SettingsPage.Section? {
        guard isHubOpen, case .page(let section)? = hub.pickedItem?.kind else { return nil }
        return section
    }

    func takePanePreview() {
        if hub.session.pointedPlace?.spot != hub.picked { hub.session.pointedPlace = nil }
        if hub.session.pointedRow != hub.session.pointedPlace?.place { hub.session.pointedRow = hub.session.pointedPlace?.place }
        if shownPage != .look { hub.session.pointedLook = nil }
        let next = isHubOpen ? PanePreview(of: hub.pickedItem, pointed: hub.session.pointedPlace?.place, demo: demoType, look: hub.session.pointedLook) : nil
        let last = panePreview
        guard next != last else { return takeDemoMenu() }
        panePreview = next
        if case .place(_, let preview)? = last { endPlacePreview(preview) }
        if case .place(let id, let preview)? = next { showPlacePreview(preview, of: id) }
        if case .look(let look)? = next { paint(look) } else if case .look? = last { paint(nil) }
        takeMenuDemo()
    }

    private func showPlacePreview(_ preview: PlacePreview, of id: String) {
        switch preview {
        case .menuBarIcon: runs.preview(mark: id)
        case .floatOutline: floatOutline = id
        case .panel, .search, .searchItems, .field: placeDemo = placeDemo(of: preview, for: id)
        case .contextMenu: break
        }
    }

    private func endPlacePreview(_ preview: PlacePreview) {
        switch preview {
        case .menuBarIcon: runs.preview(mark: nil)
        case .floatOutline: if floatOutline != nil { floatOutline = nil }
        case .panel, .search, .searchItems, .field: if placeDemo != nil { placeDemo = nil }
        case .contextMenu: break
        }
    }

    private func paint(_ look: ListedTheme?) {
        let corners = look?.layout.radius ?? (laidOut ?? Theme.Layout()).radius
        SpotTokens.take(SpotTokens.layout.with(radius: corners))
        host.paint(look?.colours ?? takenTheme.colours, corners: corners)
    }

    private var demoOrder: ContextMenuOrder? {
        switch panePreview {
        case .menu(let type)?:
            return contextMenuOrders.first { $0.type == type } ?? contextMenuOrders.first
        case .place(let id, .contextMenu)?:
            return contextMenuOrders.first { $0.actions.contains { action in
                if case .take(let spot, _) = action.action.kind { spot == id } else { false }
            } }
        default:
            return nil
        }
    }

    private func takeMenuDemo() {
        guard let order = demoOrder else {
            if menuDemo != nil { menuDemo = nil }
            return
        }
        guard menuDemo == nil else { return takeDemoMenu() }
        menuDemo = MenuDemo(type: order.type, menu: ActionMenu.preview(of: order))
        host.nextFrame { [weak self] in self?.growDemo() }
    }

    private func growDemo() {
        guard menuDemo?.isGrown == false else { return }
        change(.grow(isOpen: true)) { menuDemo?.isGrown = true }
    }

    func takeDemoMenu() {
        guard let demo = menuDemo, let order = demoOrder else { return }
        let menu = ActionMenu.preview(of: order)
        if demo.type != order.type || demo.menu != menu { menuDemo = MenuDemo(type: order.type, menu: menu, isGrown: demo.isGrown) }
    }

    private func placeDemo(of preview: PlacePreview, for id: String) -> PlaceDemo? {
        guard let entry = card(id: id) else { return nil }
        if preview == .panel { return panelDemo(adding: entry) }
        let typed = { (text: String) in String(text.prefix(SpotTokens.pagePlaceTyped)) }
        guard preview == .searchItems, let first = runsByID[id]?.list.shown.first else {
            if preview == .field { return PlaceDemo(query: "", rows: [], placements: [], chip: entry.spot.attachmentLook ?? .symbol(AttachmentChip.loadingSymbol)) }
            return laidDemo(query: typed(entry.spot.name), rows: [entry])
        }
        let query = typed(first.title)
        let items = (runsByID[id]?.list.shown ?? []).filter { $0.title.localizedCaseInsensitiveContains(query) }.prefix(SpotTokens.pagePlaceItems)
        return laidDemo(query: query, rows: items.map { Entry(spot: entry.spot, item: $0) })
    }

    private func panelDemo(adding entry: Entry) -> PlaceDemo? {
        guard !visible.contains(where: { $0.id == entry.id }), let added = addition(of: entry, at: freeCells.first ?? PanelCell(row: 0, column: 0)) else { return nil }
        let spots = added.others + [entry]
        return PlaceDemo(query: "", rows: added.laid.map { spots[$0.index] }, placements: added.laid, chip: nil)
    }

    private func laidDemo(query: String, rows: [Entry]) -> PlaceDemo {
        PlaceDemo(query: query, rows: rows, placements: panel.list(rows.map(searchSize)), chip: nil)
    }
}
