import Foundation

extension SpotsModel {
    public func float(_ id: String) {
        asOnePress { float(id, fromMenuBar: false) }
    }

    func float(_ id: String, fromMenuBar: Bool) {
        guard let entry = cards.first(where: { $0.id == id }) else { return }
        if runs.floating.contains(id), fromMenuBar || !host.isMouseDown {
            if fromMenuBar || !host.raise(id) { land(id) }
            return
        }
        if let run = runsByID[id], run.awaitsAnswer, !runs.floating.contains(id) {
            run.afterAnswer { [weak self] in self?.float(id, fromMenuBar: fromMenuBar) }
            return
        }
        readFloatLook(of: id)
        let followsDrag = !fromMenuBar && host.isMouseDown
        let kind = fromMenuBar ? .menuItem : floatKind(of: entry, followsDrag: followsDrag)
        runs.float(id, as: kind)
        host.float(entry, as: kind, followsDrag: followsDrag)
    }

    private func floatKind(of entry: Entry, followsDrag: Bool) -> FloatKind {
        guard !followsDrag else { return .pointer }
        if entry.spot.floatsAtTextCursor { return .textCursor }
        return entry.kind.opensSheet && entry.id != runs.sheet(for: .access) ? .window : .pointer
    }

    public func land(_ id: String) {
        asOnePress {
            if menuHome == .float(id) { closeMenu() }
            runs.land(id)
            host.land(id)
            if id == runs.sheet(for: .access) { endGrant() }
        }
    }

    public func handleFloatKey(_ key: ActionKey, in id: String) -> Bool {
        guard runs.floating.contains(id), let run = runsByID[id] else { return false }
        for row in (menu != nil && menuHome == .float(id) ? menuRows : floatRows(of: run, id)) where row.takes(key) {
            if let handled = row.act(key) { return handled }
        }
        return false
    }

    private func floatRows(of spotRun: SpotRun, _ id: String) -> [KeyRow] {
        let selected = spotRun.selectedItem
        let entry = card(id: id)
        let target = entry.map { Target(entry: $0, item: spotRun.targetItem, of: spotRun, in: .float) }
        let move = { (step: Int) -> @MainActor (ActionKey) -> Void in
            { key in spotRun.moveLine(by: step, toEdge: key.isCommand, isRepeat: key.isRepeat) }
        }
        return [
            .any { [self] key in
                guard let part = spotRun.panel?.parts.first(where: { $0.key == key }) else { return nil }
                press(part, of: id, in: .float(id))
                return true
            },
            .any { [self] key in
                guard let target, let action = target.frameActions.first(where: { $0.key == key }) else { return nil }
                run(action, on: target)
                return true
            },
            KeyRow("k", command: true) { [self] _ in
                guard let target else { return nil }
                openMenu(on: target)
                return true
            },
            peekRow(of: id, in: .float),
        ] + selectionRows(of: spotRun) + [
            KeyRow("left") { [self] _ in scrollTable(ofFloat: id, by: -SpotTokens.tableKeyStep) ? true : nil },
            KeyRow("right") { [self] _ in scrollTable(ofFloat: id, by: SpotTokens.tableKeyStep) ? true : nil },
            KeyRow("escape", does: { [self] _ in land(id) }),
            KeyRow("up", command: nil, does: move(-1)),
            KeyRow("down", command: nil, does: move(1)),
            KeyRow("return") { [self] _ in
                guard let selected, let entry else { return false }
                pick(selected, of: entry, in: .float)
                return true
            },
        ]
    }

    public func dropWords(_ paths: [String], on id: String) -> String? {
        guard acceptsDrop(paths, on: id, in: .float), let first = paths.first else { return nil }
        return paths.count == 1 ? "Add \(URL(fileURLWithPath: first).lastPathComponent)" : "Add \(paths.count) files"
    }

    public func pressFloatCard(_ id: String) {
        asOnePress {
            guard let entry = card(id: id) else { return }
            switch entry.kind {
            case .toggle: runsByID[id]?.pressCard()
            case .launch, .list, .slider: break
            }
        }
    }
}
