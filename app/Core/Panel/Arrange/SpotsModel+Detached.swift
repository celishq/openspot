import Foundation

extension SpotsModel {
    public func float(_ id: String) {
        float(id, isHung: false)
    }

    func float(_ id: String, isHung: Bool) {
        guard let entry = cards.first(where: { $0.id == id }) else { return }
        if runs.floating.contains(id), isHung || !host.isMouseDown {
            land(id)
            return
        }
        if let run = runsByID[id], run.awaitsAnswer, !runs.floating.contains(id) {
            run.afterAnswer { [weak self] in self?.float(id, isHung: isHung) }
            return
        }
        runs.float(id)
        if isHung { host.hang(entry) } else { host.float(entry, followsDrag: host.isMouseDown) }
    }

    func detachedPlace(of id: String) -> SheetPlace {
        place(ofSheet: id) == .window ? .window : .float
    }

    public func openWindow(_ id: String) {
        guard let entry = card(id: id) else { return }
        if let run = runsByID[id], run.awaitsAnswer, !runs.floating.contains(id) {
            run.afterAnswer { [weak self] in self?.openWindow(id) }
            return
        }
        if !runs.floating.contains(id) { runs.float(id) }
        host.window(entry)
    }

    func readWindows() {
        for id in runs.floating where place(ofSheet: id) == .window { runsByID[id]?.show(need: .change) }
    }

    public func land(_ id: String) {
        asOnePress {
            askedWindows.remove(id)
            runs.land(id)
            host.land(id)
            if id == runs.accessSheet { endGrant() }
        }
    }

    public func handleFloatKey(_ key: ActionKey, in id: String) -> Bool {
        guard runs.floating.contains(id), let run = runsByID[id] else { return false }
        for row in floatRows(of: run, id) where row.takes(key) {
            if let handled = row.act(key) { return handled }
        }
        return false
    }

    private func floatRows(of spotRun: SpotRun, _ id: String) -> [KeyRow] {
        let selected = spotRun.selectedItem
        let item = spotRun.targetItem
        let entry = card(id: id)
        let move = { (step: Int) -> @MainActor (ActionKey) -> Void in
            { key in
                if key.isCommand {
                    spotRun.list.moveLine(by: step, toEdge: true)
                } else {
                    spotRun.list.move(by: step)
                }
            }
        }
        return [
            KeyRow("return") { _ in
                guard spotRun.dryRun != nil else { return nil }
                spotRun.runDryRun()
                return true
            },
            .any { key in
                guard let part = spotRun.panel?.parts.first(where: { $0.key == key }) else { return nil }
                spotRun.press(part)
                return true
            },
            .any { [self] key in
                guard let entry, let action = spotRun.spot.frameActions(for: item).first(where: { $0.key == key }) else { return nil }
                run(action, on: Target(entry: entry, item: item), in: detachedPlace(of: id))
                return true
            },
            KeyRow("escape", does: { [self] _ in land(id) }),
            KeyRow("up", command: nil, does: move(-1)),
            KeyRow("down", command: nil, does: move(1)),
            KeyRow("return") { [self] _ in
                guard let selected, let entry else { return false }
                pick(selected, of: entry, in: detachedPlace(of: id))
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
