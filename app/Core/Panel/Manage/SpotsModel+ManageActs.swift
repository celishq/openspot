import Foundation

extension SpotsModel {
    public func togglePick(_ id: String) {
        asOnePress {
            manage.hasListFocus = true
            guard manage.toggle(id) else { return }
            showPicked()
        }
    }

    public func extendPick(to id: String) {
        asOnePress {
            manage.hasListFocus = true
            guard manage.extend(to: id) else { return }
            showPicked()
        }
    }

    public func addChosenToPanel() {
        asOnePress {
            for item in manage.chosenItems where item.isOffPanel { addToPanel(item.id) }
        }
    }

    public func removeChosenFromPanel() {
        asOnePress {
            for item in manage.chosenItems where item.isOnPanel { takeOffPanel(item.id) }
        }
    }

    public func trashChosen() {
        asOnePress {
            guard manage.choice.trashes else { return }
            for item in manage.chosenItems { _ = act(.delete, on: item.id) }
        }
    }

    public func updateAll() {
        asOnePress {
            guard let store = arrangeStore, !manage.items(of: .updates).isEmpty else { return }
            Task { await store.updateAll() }
        }
    }

    public func fix(_ id: String) {
        asOnePress {
            guard let standing = settingsBook.spots.standing(id), standing.fix != nil else { return }
            let book = settingsBook
            if standing.readiness == .review, let use = standing.lock.refused.first {
                Task { await book.review(id, use: use) }
            } else {
                Task { await book.allow(id) }
            }
        }
    }

    public func openRowMenu(at point: CGPoint) {
        asOnePress {
            guard arranging == .full, menu == nil, let id = manage.row(at: point) else { return }
            manage.hasListFocus = true
            if manage.pick(id) { showPicked() }
            openPickedMenu()
        }
    }

    public func pointRow(_ id: String, isIn: Bool) {
        asOnePress {
            guard arranging == .full else { return }
            guard isIn else {
                if manage.light.spot == id { manage.light.point(nil) }
                return
            }
            let item = manage.items.first { $0.id == id }
            manage.light.point(id, cells: item?.isOffPanel == true ? cells(forAdding: id) : [])
        }
    }

    func pointCard(_ id: String?, leaving last: String?) {
        guard arranging == .full, id != nil || (last != nil && manage.light.spot == last) else { return }
        manage.light.point(id)
    }

    public var menuBounds: CGRect? {
        arranging == .full && manage.menuRow != nil ? manage.bounds : nil
    }

    var manageRows: [KeyRow] {
        guard arranging == .full else { return [] }
        let places: [(String, ManagePlace)] = [("1", .openspot), ("2", .all), ("3", .discover)]
        let jumps = places.map { [self] key, place in
            KeyRow(key, command: true, does: { _ in self.open(place: place) })
        }
        let list: [KeyRow] = [
            KeyRow("up", act: { [self] _ in manage.hasListFocus ? movePick(by: -1) : nil }),
            KeyRow("down", act: { [self] _ in manage.hasListFocus ? movePick(by: 1) : nil }),
            KeyRow("k", command: true, act: { [self] _ in manage.hasListFocus && manage.pickedItem?.spot != nil ? openPickedMenu() : nil }),
            KeyRow(" ", act: { [self] _ in switchPicked() }),
        ]
        return jumps + list
    }

    private func movePick(by step: Int) -> Bool {
        if manage.move(by: step) { showPicked() }
        return true
    }

    private func switchPicked() -> Bool? {
        guard let item = manage.pickedItem, item.isYours else { return nil }
        if item.isOnPanel {
            takeOffPanel(item.id)
        } else if item.isOffPanel {
            addToPanel(item.id)
        }
        return true
    }

    @discardableResult
    private func openPickedMenu() -> Bool {
        guard let id = manage.picked, let entry = entries.first(where: { $0.id == id && $0.item == nil }), let row = manage.rect(ofRow: id) else { return false }
        manage.menuRow = row
        openMenu(on: Target(entry: entry, item: nil))
        return true
    }

    private func cells(forAdding id: String) -> [PanelCell] {
        guard let entry = card(id: id), let first = freeCells.first else { return [] }
        let size = panel.size(of: entry.size, at: first, among: [], choices: sizes(of: entry))
        return (0..<size.rows).flatMap { row in
            (0..<size.columns).map { PanelCell(row: first.row + row, column: first.column + $0) }
        }
    }
}
