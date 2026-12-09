import Foundation

extension SpotsModel {
    public func dragItem(_ id: String, to point: CGPoint, from start: CGPoint? = nil) {
        guard arranging == .full, gesture == nil else { return }
        if manage.drag?.id != id {
            guard var (drag, lifted) = lifted(id) else { return }
            if let start, let (fit, source) = source(of: id) { drag.hold(start, of: fit, at: source) }
            lifted.scale = drag.scale
            lifted.grab = drag.grab
            manage.drag = drag
            tip = nil
            if !manage.isPaneShown { showPane(true) }
            lift.origin = drag.corner(at: point)
            change(.move) {
                if landing == id { landing = nil }
                carry = lifted
                manage.lift(id)
            }
        }
        guard var drag = manage.drag, carry?.entry.id == id else { return }
        let corner = drag.corner(at: point)
        if lift.origin != corner { lift.origin = corner }
        let cell = cell(at: point, for: drag)
        guard cell != drag.cell else { return }
        drag.cell = cell
        manage.drag = drag
        let isOver = cell != nil
        if carry?.isOverPanel != isOver {
            change(.move) {
                carry?.isOverPanel = isOver
                carry?.scale = isOver ? 1 : drag.scale
            }
        }
        manage.light.point(id, cells: cell.map { cells(of: id, size: drag.size, at: $0) } ?? [])
    }

    public func samples(of id: String) -> SpotSamples? {
        arrangeStore?.samples[id]
    }

    public func stageFit(of item: ManageItem, in box: CGSize) -> CardFit? {
        let room = CGSize(width: box.width - 2 * SpotTokens.storeTilePadding, height: box.height - 2 * SpotTokens.storeTilePadding)
        switch item.kind {
        case .spot:
            return entry(item.id).map { CardFit(size: $0.size, in: box, room: room) }
        case .store(let spot):
            if let samples = samples(of: item.id), samples.drawsCard { return CardFit(size: samples.size, in: box, room: room) }
            return CardFit(size: Entry(spot: spot, run: nil).size, in: box, room: CGSize(width: SpotTokens.manageStageIcon, height: SpotTokens.manageStageIcon))
        case .page, .account, .row:
            return nil
        }
    }

    public func dropItem(at point: CGPoint) {
        asOnePress {
            guard let drag = manage.drag else { return }
            manage.drag = nil
            manage.lift(nil)
            manage.light.point(nil)
            guard arranging == .full, carry?.entry.id == drag.id, let cell = cell(at: point, for: drag) else { return dropCarry() }
            if drag.isStore {
                dropCarry()
                return install(drag.id, at: cell)
            }
            guard case .placed = place(drag.id, at: cell, ending: { landing = drag.id }, landed: { self.endLanding(of: drag.id) }) else { return dropCarry() }
        }
    }

    func cancelItemDrag() {
        guard manage.drag != nil else { return }
        manage.lift(nil)
        manage.light.point(nil)
        dropCarry()
    }

    func cells(of id: String, size: SpotSize, at cell: PanelCell) -> [PanelCell] {
        let choices = entry(id).map { sizes(of: $0) } ?? SpotSize.all
        let fit = panel.size(of: size, at: cell, among: [], choices: choices)
        return (0..<fit.rows).flatMap { row in
            (0..<fit.columns).map { PanelCell(row: cell.row + row, column: cell.column + $0) }
        }
    }

    private func lifted(_ id: String) -> (ManageDrag, SpotCarry)? {
        guard let item = manage.items.first(where: { $0.id == id }) else { return nil }
        switch item.kind {
        case .spot where item.isOffPanel:
            guard let entry = card(id: id) else { return nil }
            var carry = SpotCarry(entry: entry, size: entry.size)
            carry.isOverPanel = false
            return (ManageDrag(id: id, size: entry.size, isStore: false), carry)
        case .store(let spot) where !item.isInstalled:
            let entry = Entry(spot: spot, run: nil)
            var carry = SpotCarry(entry: entry, size: entry.size, face: samples(of: id)?.face ?? .empty)
            carry.isOverPanel = false
            return (ManageDrag(id: id, size: entry.size, isStore: true), carry)
        default:
            return nil
        }
    }

    private func dropCarry() {
        guard carry != nil else { return }
        change(.move) { carry = nil }
    }

    private func install(_ id: String, at cell: PanelCell) {
        guard let store = arrangeStore else { return }
        manage.dropped = (id, cell)
        if manage.pick(id) { showPicked() }
        Task {
            guard await store.show(id, search: nil), manage.picked == id else { return }
            getPicked()
        }
    }

    private func source(of id: String) -> (CardFit, CGRect)? {
        guard manage.shownLayout == .icon, let item = manage.items.first(where: { $0.id == id }), let tile = manage.rect(ofRow: id) else { return nil }
        guard let fit = stageFit(of: item, in: CGSize(width: tile.width, height: SpotTokens.manageStage)) else { return nil }
        return (fit, fit.rect.offsetBy(dx: tile.minX, dy: tile.minY))
    }

    private func cell(at point: CGPoint, for drag: ManageDrag) -> PanelCell? {
        let origin = SpotTokens.panelOrigin(scrollOffset: panelScroll)
        let inPanel = CGPoint(x: point.x - origin.x, y: point.y - origin.y)
        let bounds = CGRect(x: 0, y: 0, width: panel.width, height: panel.height)
        guard bounds.contains(inPanel) else { return nil }
        return panel.cell(near: drag.corner(at: inPanel), for: drag.size)
    }
}
