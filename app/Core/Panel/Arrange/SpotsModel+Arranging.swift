import Foundation
import Observation

extension SpotsModel {

    public func sizes(of entry: Entry) -> [SpotSize] {
        entry.item == nil ? entry.spot.shape.offeredSizes(of: entry.spot.sizes) : [entry.size]
    }

    func enterArrange(motion: PanelMotion?, _ mode: () -> Void) {
        leaveMenu()
        missedSearch.drop()
        letGo = nil
        change(motion) {
            mode()
            query = ""
            forgetArrangements()
            updateVisible()
        }
        hideAttachments()
    }

    func beginQuickArrange() {
        asOnePress {
            guard openSheetID == nil else { return }
            enterArrange(motion: .move) { isQuickArranging = true }
        }
    }

    func arrangeByKey() {
        guard command == .held, !isArranging, openSheetID == nil, menu == nil, form == nil, recording == nil,
              query.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        beginQuickArrange()
    }

    func holdCommand(_ isHeld: Bool) {
        guard isHeld != (command != .up) else { return }
        command = isHeld ? .held : .up
        if !isHeld { endQuickArranging() }
    }

    func spoilCommand(by key: ActionKey) {
        guard key.isCommand, command != .up else { return }
        if command != .spoiled { command = .spoiled }
        guard isQuickArranging else { return }
        if gesture != nil { dropGesture() }
        endArranging(moving: false)
    }

    func endQuickArranging() {
        guard isQuickArranging, command == .up, gesture == nil, landing == nil else { return }
        endArranging()
    }

    public func takesOffPanel(_ entry: Entry) -> Bool {
        entry.item == nil && entry.spot.host == nil && entry.spot.fault == nil
    }

    public func takeOffPanel(_ id: String) {
        asOnePress {
            guard let entry = visible.first(where: { $0.id == id }), takesOffPanel(entry) else { return }
            let before = panelSnapshot
            let next: KeptConfig
            do {
                next = try files.config.change(from: kept) { $0.arrangement.set(isOnPanel: false, of: id) }
            } catch {
                if carry != nil { change(.move) { carry = nil } }
                return toast(.failure("\(entry.spot.name) stays on the panel. \(Self.reason(error))"))
            }
            change(.move, {
                reload(patching: nil, to: next)
                if carry != nil { carry = nil }
            }, completion: { self.endLanding(of: id) })
            keepUndo(of: before, as: .remove)
        }
    }

    public func endArranging(moving: Bool = true) {
        asOnePress {
            guard isQuickArranging else { return }
            stopDragWait()
            leave(motion: moving ? .move : nil) { isQuickArranging = false }
        }
    }

    func leave(motion: PanelMotion?, ending: () -> Void) {
        change(motion) { [self] in
            ending()
            tip = nil
            gesture = nil
            landing = nil
            carry = nil
            dropLookCard()
            pointerMove = nil
            selection = .card(0)
            forgetArrangements()
            updateVisible()
        }
        takePanePreview()
    }

    func moveSelectedSpot(dx: Int, dy: Int) {
        guard let entry = selectedEntry, let here = placement(of: entry.id) else { return }
        moveSpot(entry.id, to: PanelCell(row: here.row + dy, column: here.column + dx))
    }

    func placement(of id: String) -> SpotPlacement? {
        guard let index = visible.firstIndex(where: { $0.id == id }) else { return nil }
        return placements.first { $0.index == index }
    }

    public func moveSpot(_ id: String, to cell: PanelCell) {
        guard let here = placement(of: id),
              let layout = panel.moved(here.index, to: cell, size: here.size, in: placements),
              layout != placements else { return }
        saveLayout(layout, as: .move, selecting: id)
    }

    public func prefer(_ size: SpotSize, for id: String) {
        guard let here = placement(of: id),
              let layout = panel.moved(here.index, to: here.cell, size: size, in: placements) else { return }
        saveLayout(layout, as: .resize, selecting: id, also: { $0.set(size: size, of: id) })
    }

    public func set(columns: Int) {
        asOnePress {
            let next = PanelLayout(columns: columns)
            guard next != panel else { return }
            let before = panelSnapshot
            do {
                try write(.columns) { $0.set(columns: columns) }
            } catch {
                return toast(.failure("Openspot could not save the columns. \(Self.reason(error))"))
            }
            panel = next
            if selectedEntry == nil { selection = .card(0) }
            keepUndo(of: before, as: .columns)
        }
    }

    func saveLayout(_ layout: [SpotPlacement], as change: PanelChange, of spots: [Entry]? = nil, selecting id: String, ending: () -> Void = {}, landed: @escaping @MainActor () -> Void = {}, also: (inout SpotChoices) -> Void = { _ in }) {
        let count = panel.columns
        let spots = spots ?? visible
        let changes = layout.filter { spots.indices.contains($0.index) }.map { (spots[$0.index], $0) }
        save(change) { next in
            for (entry, placement) in changes {
                if entry.cell(in: panel) != placement.cell { next.set(cell: placement.cell, of: entry.id, columns: count) }
                if entry.size != placement.size { next.set(size: entry.spot.shape.keptSize(of: placement.size, in: entry.spot.sizes), of: entry.id) }
            }
            also(&next)
        }
        land(selecting: id, ending: ending, landed: landed)
    }

    @discardableResult
    func save(_ change: PanelChange, _ edit: (inout SpotChoices) -> Void) -> Bool {
        let before = panelSnapshot
        do {
            try write(.spots) { edit(&$0.arrangement) }
        } catch {
            toast(.failure("Openspot could not save the spots. \(Self.reason(error))"))
            return false
        }
        keepUndo(of: before, as: change)
        return true
    }

    private func land(selecting id: String, ending: () -> Void = {}, landed: @escaping @MainActor () -> Void = {}) {
        change(.move, {
            ending()
            rebuildEntries()
            if let place = visible.firstIndex(where: { $0.id == id }) { selection = .card(place) }
            carryHome()
        }, completion: landed)
    }
}
