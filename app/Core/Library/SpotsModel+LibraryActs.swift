import Foundation

extension SpotsModel {
    public func togglePick(_ id: String) {
        asOnePress {
            library.session.hasListFocus = true
            library.toggle(id)
        }
    }

    public func extendPick(to id: String) {
        asOnePress {
            library.session.hasListFocus = true
            library.extend(to: id)
        }
    }

    public func choose(_ ids: Set<String>, isKey: Bool = false) {
        asOnePress {
            revealingPane {
                library.session.hasListFocus = true
                library.choose(ids, isKey: isKey)
            }
        }
    }

    public func handleKey(_ key: ActionKey, editing: LibraryEditing) -> Bool {
        guard !isLibraryOpen || editing == .none || key.name == "escape" || key.isCommand && key.name.count == 1 else { return false }
        return takeZoomKey(key) || handleKey(key)
    }

    public func findInLibrary() {
        asOnePress {
            library.focusSearch()
        }
    }

    public func takeSearchKey(_ key: ActionKey, editing: LibraryEditing) -> LibrarySearchTurn? {
        guard isLibraryOpen, menu == nil, !hasLibraryPage, gesture == nil, carry == nil, let turn = library.searchTurn(of: key, editing: editing) else { return nil }
        asOnePress {
            switch turn {
            case .focus: library.focusSearch()
            case .clear: searchLibrary("")
            case .close: endArranging()
            case .follow: followSearch()
            }
        }
        return turn
    }

    func lightChange(of id: String) {
        guard isLibraryOpen, let index = visible.firstIndex(where: { $0.id == id }), let card = placements.first(where: { $0.index == index }) else { return }
        library.session.flash.flash(card)
    }

    public func trashChosen() {
        asOnePress {
            guard library.choice.trashes else { return }
            for item in library.chosenItems where item.canRemove { _ = act(.delete, on: item.id) }
        }
    }

    public func updateChosen() {
        asOnePress {
            guard let store = libraryStore, library.choice.updates else { return }
            let ids = library.chosenItems.filter(\.hasUpdate).map(\.id)
            Task { await store.update(ids) }
        }
    }

    public func updateAll() {
        asOnePress {
            guard let store = libraryStore, library.installed.contains(where: \.hasUpdate) else { return }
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
            guard isLibraryOpen, menu == nil, let id = library.row(at: point) else { return }
            library.session.hasListFocus = true
            library.pick(id)
            takePick()
            openPickedMenu(at: point)
        }
    }

    public func showPickedMenu(at click: CGPoint? = nil) {
        asOnePress {
            guard isLibraryOpen, menu == nil else { return }
            openPickedMenu(at: click, from: click.map(library.toolbarFoot))
        }
    }

    public func restingFrame(of menu: ActionMenu, item: CGRect, bounds: CGRect) -> ActionMenuFrame {
        guard isLibraryOpen, library.session.menuRow != nil else { return ActionMenuFrame(item: item, menu: menu, bounds: bounds) }
        let shown = library.bounds ?? bounds
        guard let pointer = library.session.menuPointer else { return ActionMenuFrame(item: item, menu: menu, bounds: shown) }
        return ActionMenuFrame(row: item, pointer: pointer, height: SpotTokens.menuHeight(rows: menu.fullLines) + menu.headRoom, bounds: shown)
    }

    var libraryPageRow: KeyRow {
        .any { [self] key in
            guard hasLibraryPage else { return nil }
            guard key.name == "escape" || (key.isCommand && key.name == "w") else { return false }
            libraryStore?.dismissAsk()
            return true
        }
    }

    var libraryRows: [KeyRow] {
        guard isLibraryOpen else { return [] }
        return [
            KeyRow("up", act: { [self] _ in library.session.hasListFocus ? movePick(by: -1) : nil }),
            KeyRow("down", act: { [self] _ in library.session.hasListFocus ? movePick(by: 1) : nil }),
            KeyRow("k", command: true, act: { [self] _ in library.session.hasListFocus && library.pickedItem?.spot != nil ? openPickedMenu() : nil }),
            KeyRow(" ", act: { [self] _ in switchPicked() }),
            KeyRow("1", command: true, act: { [self] _ in showLayout(.list) }),
            KeyRow("2", command: true, act: { [self] _ in showLayout(.icon) }),
            KeyRow("backspace", command: true, act: { [self] _ in library.session.hasListFocus && library.choice.trashes ? trashPicked() : nil }),
        ]
    }

    func movePick(by step: Int) -> Bool {
        library.move(by: step)
        return true
    }

    private func showLayout(_ layout: LibraryLayout) -> Bool {
        show(layout: layout)
        return true
    }

    private func trashPicked() -> Bool {
        trashChosen()
        return true
    }

    private func switchPicked() -> Bool? {
        guard let item = library.pickedItem, item.isYours else { return nil }
        if let act = item.panelAct { setOnPanel(act == .add, of: [item.id]) }
        return true
    }

    @discardableResult
    private func openPickedMenu(at point: CGPoint? = nil, from trigger: CGRect? = nil) -> Bool {
        guard let id = library.picked, let entry = entries.first(where: { $0.id == id && $0.item == nil }), let row = trigger ?? library.rect(ofRow: id) else { return false }
        library.session.menuRow = row
        library.session.menuPointer = point
        openMenu(on: Target(entry: entry, item: nil))
        return true
    }
}
