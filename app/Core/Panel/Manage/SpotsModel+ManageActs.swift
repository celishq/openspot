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

    public func choose(_ ids: Set<String>, isKey: Bool = false) {
        asOnePress {
            manage.hasListFocus = true
            guard manage.choose(ids, isKey: isKey) else { return }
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

    public func switchPickedPanel() {
        asOnePress {
            _ = switchPicked()
        }
    }

    public func takeSearchKey(_ key: ActionKey, editing: ManageEditing) -> ManageSearchTurn? {
        guard arranging == .full, menu == nil, !hasArrangePage, gesture == nil, carry == nil, let turn = manage.searchTurn(of: key, editing: editing) else { return nil }
        asOnePress {
            switch turn {
            case .focus: manage.focusSearch()
            case .clear: searchManage("")
            case .close: endArranging()
            case .follow: followSearch()
            }
        }
        return turn
    }

    func lightChange(of id: String) {
        guard arranging == .full, let index = visible.firstIndex(where: { $0.id == id }), let card = placements.first(where: { $0.index == index }) else { return }
        change(.fade, { manage.light.flash(card) }, completion: { [self] in
            change(.fade) { manage.light.flash(nil) }
        })
    }

    public func trashChosen() {
        asOnePress {
            guard manage.choice.trashes else { return }
            for item in manage.chosenItems where item.canRemove { _ = act(.delete, on: item.id) }
        }
    }

    public func updateChosen() {
        asOnePress {
            guard let store = arrangeStore, manage.choice.updates else { return }
            let ids = manage.chosenItems.filter(\.hasUpdate).map(\.id)
            Task { await store.update(ids) }
        }
    }

    public func updateAll() {
        asOnePress {
            guard let store = arrangeStore, manage.installed.contains(where: \.hasUpdate) else { return }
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
            openPickedMenu(at: point)
        }
    }

    public func showPickedMenu(at click: CGPoint? = nil) {
        asOnePress {
            guard arranging == .full, menu == nil else { return }
            openPickedMenu(at: click, from: click.map(manage.toolbarFoot))
        }
    }

    public var menuBounds: CGRect? {
        arranging == .full && manage.menuRow != nil ? manage.bounds : nil
    }

    public func restingFrame(of menu: ActionMenu, item: CGRect, bounds: CGRect) -> ActionMenuFrame {
        let shown = menuBounds ?? bounds
        guard arranging == .full, manage.menuRow != nil, let pointer = manage.menuPointer else { return ActionMenuFrame(item: item, menu: menu, bounds: shown) }
        return ActionMenuFrame(row: item, pointer: pointer, height: SpotTokens.menuHeight(rows: menu.fullLines) + menu.headRoom, bounds: shown)
    }

    var manageRows: [KeyRow] {
        guard arranging == .full else { return [] }
        return [
            KeyRow("up", act: { [self] _ in manage.hasListFocus ? movePick(by: -1) : nil }),
            KeyRow("down", act: { [self] _ in manage.hasListFocus ? movePick(by: 1) : nil }),
            KeyRow("k", command: true, act: { [self] _ in manage.hasListFocus && manage.pickedItem?.spot != nil ? openPickedMenu() : nil }),
            KeyRow(" ", act: { [self] _ in switchPicked() }),
            KeyRow("p", command: true, shift: true, does: { [self] _ in toggleInspector() }),
            KeyRow("1", command: true, act: { [self] _ in showLayout(.list) }),
            KeyRow("2", command: true, act: { [self] _ in showLayout(.icon) }),
            KeyRow("backspace", command: true, act: { [self] _ in manage.hasListFocus && manage.choice.trashes ? trashPicked() : nil }),
        ]
    }

    func movePick(by step: Int) -> Bool {
        if manage.move(by: step) { showPicked() }
        return true
    }

    private func showLayout(_ layout: ManageLayout) -> Bool {
        show(layout: layout)
        return true
    }

    private func trashPicked() -> Bool {
        trashChosen()
        return true
    }

    private func switchPicked() -> Bool? {
        guard let item = manage.pickedItem, item.isYours else { return nil }
        switch item.panelAct {
        case .add: addToPanel(item.id)
        case .remove: takeOffPanel(item.id)
        case nil: break
        }
        return true
    }

    @discardableResult
    private func openPickedMenu(at point: CGPoint? = nil, from trigger: CGRect? = nil) -> Bool {
        guard let id = manage.picked, let entry = entries.first(where: { $0.id == id && $0.item == nil }), let row = trigger ?? manage.rect(ofRow: id) else { return false }
        manage.menuRow = row
        manage.menuPointer = point
        openMenu(on: Target(entry: entry, item: nil))
        return true
    }
}
