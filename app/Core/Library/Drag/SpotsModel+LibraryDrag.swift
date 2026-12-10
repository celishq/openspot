import Foundation

extension SpotsModel {
    public func dragItem(_ id: String, to point: CGPoint, from start: CGPoint? = nil) {
        guard isLibraryOpen, gesture == nil else { return }
        if library.session.drag?.id != id {
            guard var (drag, lifted) = lifted(id) else { return }
            if let start, let (fit, source) = source(of: id) { drag.hold(start, of: fit, at: source) }
            lifted.scale = drag.scale
            lifted.grab = drag.grab
            library.session.drag = drag
            tip = nil
            if !library.isPaneShown { showPane(true) }
            lift.origin = drag.corner(at: point)
            change(.move) {
                if landing == id { landing = nil }
                carry = lifted
                library.session.lift(id)
            }
        }
        guard var drag = library.session.drag, carry?.entry.id == id else { return }
        let corner = drag.corner(at: point)
        if lift.origin != corner { lift.origin = corner }
        let cell = cell(at: point, for: drag)
        guard cell != drag.cell else { return }
        drag.cell = cell
        library.session.drag = drag
        let isOver = cell != nil
        if carry?.isOverPanel != isOver {
            change(.move) {
                carry?.isOverPanel = isOver
                carry?.scale = isOver ? library.scale : drag.scale
            }
        }
        library.session.light.point(cell.map { cells(of: id, size: drag.size, at: $0) } ?? [])
    }

    public func samples(of id: String) -> SpotSamples? {
        libraryStore?.samples[id]
    }

    public func storeCardSize(of spot: Spot, id: String) -> SpotSize {
        guard let samples = samples(of: id), samples.drawsCard else { return Entry(spot: spot, run: nil).size }
        return samples.size
    }

    public func storeCardState(of spot: Spot, id: String) -> SpotState? {
        guard let samples = samples(of: id), let first = samples.first else { return nil }
        return samples.card(of: first.sample, for: spot)
    }

    public func stageFit(of item: LibraryListItem, in box: CGSize) -> CardFit? {
        let room = CGSize(width: box.width - 2 * SpotTokens.storeTilePadding, height: box.height - 2 * SpotTokens.storeTilePadding)
        switch item.kind {
        case .spot:
            return entry(item.id).map { CardFit(size: $0.size, in: box, room: room) }
        case .store(let spot):
            return CardFit(size: storeCardSize(of: spot, id: item.id), in: box, room: room)
        case .page, .account, .row:
            return nil
        }
    }

    public func dropItem(at point: CGPoint) {
        asOnePress {
            guard let drag = library.session.drag else { return }
            library.session.drag = nil
            endItemDrag()
            guard isLibraryOpen, carry?.entry.id == drag.id, let cell = cell(at: point, for: drag) else { return dropCarry() }
            if drag.isStore {
                dropCarry()
                return get(drag.id, at: cell)
            }
            guard case .placed = place(drag.id, at: cell, ending: { landing = drag.id }, landed: { self.endLanding(of: drag.id) }) else { return dropCarry() }
        }
    }

    func cancelItemDrag() {
        guard library.session.drag != nil else { return }
        endItemDrag()
        dropCarry()
    }

    private func endItemDrag() {
        library.session.lift(nil)
        library.session.light.point([])
    }

    func cells(of id: String, size: SpotSize, at cell: PanelCell) -> [PanelCell] {
        let choices = entry(id).map { sizes(of: $0) } ?? SpotSize.all
        let fit = panel.size(of: size, at: cell, among: [], choices: choices)
        return (0..<fit.rows).flatMap { row in
            (0..<fit.columns).map { PanelCell(row: cell.row + row, column: cell.column + $0) }
        }
    }

    private func lifted(_ id: String) -> (LibraryDrag, SpotCarry)? {
        guard let item = library.items.first(where: { $0.id == id }) else { return nil }
        switch item.kind {
        case .spot where item.panel == .off:
            guard let entry = card(id: id) else { return nil }
            var carry = SpotCarry(entry: entry, size: entry.size)
            carry.isOverPanel = false
            return (LibraryDrag(id: id, size: entry.size, isStore: false), carry)
        case .store(let spot) where !item.isInstalled:
            let entry = Entry(spot: spot, run: nil)
            var carry = SpotCarry(entry: entry, size: entry.size, face: samples(of: id)?.face ?? .empty)
            carry.isOverPanel = false
            return (LibraryDrag(id: id, size: entry.size, isStore: true), carry)
        default:
            return nil
        }
    }

    private func dropCarry() {
        guard carry != nil else { return }
        change(.move) { carry = nil }
    }

    private func source(of id: String) -> (CardFit, CGRect)? {
        guard library.shownLayout == .icon, let item = library.items.first(where: { $0.id == id }), let tile = library.rect(ofRow: id) else { return nil }
        guard let fit = stageFit(of: item, in: CGSize(width: tile.width, height: SpotTokens.libraryStage)) else { return nil }
        let source = fit.rect.offsetBy(dx: tile.minX, dy: tile.minY)
        let scale = library.scale
        return (fit, CGRect(x: source.minX / scale, y: source.minY / scale, width: source.width / scale, height: source.height / scale))
    }

    private func cell(at point: CGPoint, for drag: LibraryDrag) -> PanelCell? {
        let origin = panelOrigin(scrollOffset: panelScroll)
        let inPanel = CGPoint(x: point.x - origin.x, y: point.y - origin.y)
        let bounds = CGRect(x: 0, y: 0, width: panel.width, height: panel.height)
        guard bounds.contains(inPanel) else { return nil }
        return panel.cell(near: drag.corner(at: inPanel), for: drag.size)
    }
}
