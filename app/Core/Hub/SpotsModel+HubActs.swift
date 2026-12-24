import Foundation

extension SpotsModel {
    public func togglePick(_ id: String) {
        asOnePress {
            hub.session.hasListFocus = true
            hub.toggle(id)
        }
    }

    public func extendPick(to id: String) {
        asOnePress {
            hub.session.hasListFocus = true
            hub.extend(to: id)
        }
    }

    public func choose(_ ids: Set<String>, isKey: Bool = false) {
        asOnePress {
            revealingPane {
                hub.session.hasListFocus = true
                hub.choose(ids, isKey: isKey)
            }
        }
    }

    public func handleKey(_ key: ActionKey, editing: HubEditing) -> Bool {
        guard !isHubOpen || editing == .none || key.name == "escape" || key.isCommand && key.name.count == 1 else { return false }
        guard key != ActionKey(name: "w", isCommand: true) || hasHubPage else { return false }
        return takeZoomKey(key) || handleKey(key)
    }

    public func findInHub() {
        asOnePress {
            hub.focusSearch()
        }
    }

    public func takeSearchKey(_ key: ActionKey, editing: HubEditing) -> HubSearchTurn? {
        guard isHubOpen, menu == nil, !hasHubPage, gesture == nil, carry == nil, let turn = hub.searchTurn(of: key, editing: editing) else { return nil }
        asOnePress {
            switch turn {
            case .focus: hub.focusSearch()
            case .clear: searchHub("")
            case .close: closeHub()
            case .follow: followSearch()
            }
        }
        return turn
    }

    func lightChange(of id: String) {
        guard isHubOpen, let index = visible.firstIndex(where: { $0.id == id }), let card = placements.first(where: { $0.index == index }) else { return }
        hub.session.flash.flash(card)
    }

    public func trashChosen() {
        asOnePress {
            guard hub.choice.trashes else { return }
            for item in hub.chosenItems where item.canRemove { _ = act(.delete, on: item.id) }
        }
    }

    public func updateChosen() {
        asOnePress {
            guard let store = hubStore, hub.choice.updates else { return }
            let ids = hub.chosenItems.filter(\.hasUpdate).map(\.id)
            Task { await store.update(ids) }
        }
    }

    public func updateAll() {
        asOnePress {
            guard let store = hubStore, hub.installed.contains(where: \.hasUpdate) else { return }
            Task { await store.updateAll() }
        }
    }

    public func fix(_ id: String) {
        asOnePress {
            guard let standing = settingsBook.spots.standing(id) else { return }
            let book = settingsBook
            Task { await book.fix(standing) }
        }
    }

    public func openRowMenu(at point: CGPoint) {
        asOnePress {
            guard isHubOpen, menu == nil else { return }
            guard let id = hub.row(at: point) else { return openPaneMenu(at: point) }
            hub.session.hasListFocus = true
            hub.pick(id)
            takePick()
            openPickedMenu(at: point)
        }
    }

    private func openPaneMenu(at point: CGPoint) {
        let scale = hub.scale
        let origin = panelOrigin(scrollOffset: panelScroll)
        let inPanel = CGPoint(x: point.x / scale - origin.x, y: point.y / scale - origin.y)
        guard hub.isPaneShown, hub.paneHolds(CGPoint(x: point.x / scale, y: point.y / scale)), let placement = placements.first(where: { $0.rect.contains(inPanel) }) else { return }
        let card = placement.rect.offsetBy(dx: origin.x, dy: origin.y)
        hub.session.hasListFocus = false
        selection = .card(placement.index)
        hub.session.menuRow = CGRect(x: card.minX * scale, y: card.minY * scale, width: card.width * scale, height: card.height * scale)
        hub.session.menuPointer = point
        openMenu(on: Target(entry: visible[placement.index], item: nil))
    }

    public func showPickedMenu(at click: CGPoint? = nil) {
        asOnePress {
            guard isHubOpen, menu == nil else { return }
            openPickedMenu(at: click, from: click.map(hub.toolbarFoot))
        }
    }

    public func restingFrame(of menu: ActionMenu, item: CGRect, bounds: CGRect) -> ActionMenuFrame {
        guard isHubOpen, hub.session.menuRow != nil else { return ActionMenuFrame(item: item, menu: menu, bounds: bounds) }
        let shown = hub.bounds ?? bounds
        guard let pointer = hub.session.menuPointer else { return ActionMenuFrame(item: item, menu: menu, bounds: shown) }
        return ActionMenuFrame(row: item, pointer: pointer, height: menu.fullHeight, bounds: shown)
    }

    var hubPageRow: KeyRow {
        .any { [self] key in
            guard hasHubPage else { return nil }
            guard key.name == "escape" || (key.isCommand && key.name == "w") else { return false }
            hubStore?.dismissAsk()
            return true
        }
    }

    var hubRows: [KeyRow] {
        guard isHubOpen else { return [] }
        return [
            KeyRow("up", act: { [self] key in hub.session.hasListFocus ? movePick(by: -1, isRepeat: key.isRepeat) : nil }),
            KeyRow("down", act: { [self] key in hub.session.hasListFocus ? movePick(by: 1, isRepeat: key.isRepeat) : nil }),
            KeyRow("k", command: true, act: { [self] _ in hub.session.hasListFocus && hub.pickedItem?.spot != nil ? openPickedMenu() : nil }),
            KeyRow(" ", act: { [self] _ in switchPicked() }),
            KeyRow("backspace", command: true, act: { [self] _ in hub.session.hasListFocus && hub.choice.trashes ? trashPicked() : nil }),
        ] + HubTab.allCases.enumerated().map { [self] index, tab in
            KeyRow("\(index + 1)", command: true, does: { _ in self.show(tab: tab) })
        }
    }

    func movePick(by step: Int, isRepeat: Bool = false) -> Bool {
        hub.move(by: step, isRepeat: isRepeat)
        return true
    }

    private func trashPicked() -> Bool {
        trashChosen()
        return true
    }

    private func switchPicked() -> Bool? {
        guard let item = hub.pickedItem, item.isYours else { return nil }
        if let act = item.panelAct { setOnPanel(act == .add, of: [item.id]) }
        return true
    }

    @discardableResult
    private func openPickedMenu(at point: CGPoint? = nil, from trigger: CGRect? = nil) -> Bool {
        guard let id = hub.picked, let entry = entries.first(where: { $0.id == id && $0.item == nil }), let row = trigger ?? hub.rect(ofRow: id) else { return false }
        hub.session.menuRow = row
        hub.session.menuPointer = point
        openMenu(on: Target(entry: entry, item: nil))
        return true
    }
}
