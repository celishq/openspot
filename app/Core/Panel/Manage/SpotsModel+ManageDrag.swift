import Foundation

extension SpotsModel {
    public func dragItem(_ id: String, to point: CGPoint) {
        guard arranging == .full, gesture == nil else { return }
        if manage.drag?.id != id {
            guard let (drag, lifted) = lifted(id) else { return }
            manage.drag = drag
            tip = nil
            lift.origin = corner(at: point)
            change(.move) {
                if landing == id { landing = nil }
                carry = lifted
                manage.lift(id)
            }
        }
        guard var drag = manage.drag, carry?.entry.id == id else { return }
        let corner = corner(at: point)
        if lift.origin != corner { lift.origin = corner }
        let cell = cell(at: point, for: drag.size)
        guard cell != drag.cell else { return }
        drag.cell = cell
        manage.drag = drag
        if carry?.isOverPanel != (cell != nil) { carry?.isOverPanel = cell != nil }
        manage.light.point(id, cells: cell.map { cells(of: id, size: drag.size, at: $0) } ?? [])
    }

    public func dropItem(at point: CGPoint) {
        asOnePress {
            guard let drag = manage.drag else { return }
            manage.drag = nil
            manage.lift(nil)
            manage.light.point(nil)
            guard arranging == .full, carry?.entry.id == drag.id, let cell = cell(at: point, for: drag.size) else { return dropCarry() }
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
            var carry = SpotCarry(entry: entry, size: entry.size, face: item.samples?.face ?? .empty)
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

    private func corner(at point: CGPoint) -> CGPoint {
        CGPoint(x: point.x - SpotTokens.cell / 2, y: point.y - SpotTokens.cell / 2)
    }

    private func cell(at point: CGPoint, for size: SpotSize) -> PanelCell? {
        let origin = SpotTokens.panelOrigin(scrollOffset: panelScroll)
        let inPanel = CGPoint(x: point.x - origin.x, y: point.y - origin.y)
        let bounds = CGRect(x: 0, y: 0, width: panel.width, height: panel.height)
        guard bounds.contains(inPanel) else { return nil }
        let corner = corner(at: inPanel)
        return panel.cell(near: corner, for: size)
    }
}
