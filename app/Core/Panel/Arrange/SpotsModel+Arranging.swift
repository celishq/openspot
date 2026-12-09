import Foundation
import Observation

extension SpotsModel {

    public func sizes(of entry: Entry) -> [SpotSize] {
        entry.item == nil ? SpotSize.all : [entry.size]
    }

    public func arrange() {
        asOnePress {
            guard arranging != .full else { return }
            if openSheetID != nil { closeSheet(moving: false) }
            showWindow()
            readColumns()
            begin(.full)
        }
    }

    public func focusLibrary() -> Bool {
        guard arranging == .full else { return false }
        host.focusLibrary()
        return true
    }

    private func begin(_ mode: ArrangeMode) {
        asOnePress {
            guard openSheetID == nil else { return }
            leaveMenu()
            missedSearch.drop()
            if mode == .full {
                libraryLanding = []
                openArrangeStore()
            }
            change(.move) {
                arranging = mode
                query = ""
                forgetArrangements()
                updateVisible()
            }
            if mode == .full {
                openManage()
                isOpeningLibrary = true
                host.arrange(true)
                isOpeningLibrary = false
                host.nextFrame { [self] in moveIntoLibrary() }
            }
            hideAttachments()
        }
    }

    private func moveIntoLibrary() {
        asOnePress {
            guard arranging == .full, !isPanelOverPane else { return landLibrary() }
            change(.move, { isPanelOverPane = true }, completion: { [self] in
                landLibrary()
                guard arranging == .full, !isPanelInLibrary else { return }
                isPanelInLibrary = true
                host.nextFrame { [self] in
                    guard arranging == .full, isPanelInLibrary else { return }
                    host.dock(true)
                }
            })
        }
    }

    func libraryLanded() async {
        guard libraryLanding != nil else { return }
        await withCheckedContinuation { libraryLanding?.append($0) }
    }

    private func landLibrary() {
        let waiting = libraryLanding ?? []
        libraryLanding = nil
        waiting.forEach { $0.resume() }
    }

    func arrangeByKey() {
        guard command == .held, !isArranging, openSheetID == nil, menu == nil, form == nil, recording == nil,
              query.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        begin(.quick)
    }

    func holdCommand(_ isHeld: Bool) {
        guard isHeld != (command != .up) else { return }
        command = isHeld ? .held : .up
        if !isHeld { endQuickArranging() }
    }

    func spoilCommand(by key: ActionKey) {
        guard key.isCommand, command != .up else { return }
        if command != .spoiled { command = .spoiled }
        guard arranging == .quick else { return }
        if gesture != nil { dropGesture() }
        endArranging(moving: false)
    }

    func endQuickArranging() {
        guard arranging == .quick, command == .up, gesture == nil, landing == nil else { return }
        endArranging()
    }

    public func takesOffPanel(_ entry: Entry) -> Bool {
        entry.item == nil && entry.spot.host == nil && entry.spot.fault == nil
    }

    public func takeOffPanel(_ id: String) {
        asOnePress {
            guard let entry = visible.first(where: { $0.id == id }), takesOffPanel(entry) else { return }
            let before = panelSnapshot
            rememberArrangement()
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
            tell(.remove(entry.spot.name), undoing: before)
        }
    }

    public func endArranging(moving: Bool = true) {
        asOnePress {
            guard isArranging else { return }
            stopDragWait()
            let wasFull = arranging == .full
            endPlacePreview()
            if wasFull {
                landLibrary()
                manage.settlePane()
                saveColumns()
                host.dock(false)
            }
            change(moving ? .move : nil, {
                if isPanelInLibrary { isPanelInLibrary = false }
                if isPanelOverPane { isPanelOverPane = false }
                if slotOffer != nil { slotOffer = nil }
                if pointedSlot != nil { pointedSlot = nil }
                arranging = nil
                tip = nil
                gesture = nil
                landing = nil
                carry = nil
                pointerMove = nil
                selected = 0
                forgetArrangements()
                arrangeStore = nil
                if settingsBook.isOpen { settingsBook.closed() }
                updateVisible()
            }, completion: { [self] in
                if wasFull, arranging != .full { host.land() }
            })
            if wasFull {
                host.nextFrame { [self] in
                    if arranging != .full { host.arrange(false) }
                }
            }
            takePagePreview()
        }
    }

    func moveSelectedSpot(dx: Int, dy: Int) {
        guard placements.indices.contains(selected), let entry = selectedEntry else { return }
        let here = placements[selected]
        moveSpot(entry.id, to: PanelCell(row: here.row + dy, column: here.column + dx))
    }

    public func moveSpot(_ id: String, to cell: PanelCell) {
        guard let index = visible.firstIndex(where: { $0.id == id }), placements.indices.contains(index),
              let layout = panel.moved(index, to: cell, size: placements[index].size, in: placements),
              layout != placements else { return }
        saveLayout(layout, as: .move(visible[index].spot.name), selecting: id)
    }

    public func prefer(_ size: SpotSize, for id: String) {
        guard let index = visible.firstIndex(where: { $0.id == id }), placements.indices.contains(index),
              let layout = panel.moved(index, to: placements[index].cell, size: size, in: placements) else { return }
        saveLayout(layout, as: .resize(visible[index].spot.name), selecting: id, also: { $0.set(size: size, of: id) })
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
            if !visible.indices.contains(selected) { selected = 0 }
            tell(.columns(columns), undoing: before)
        }
    }

    func saveLayout(_ layout: [SpotPlacement], as change: PanelChange, of spots: [Entry]? = nil, selecting id: String, ending: () -> Void = {}, landed: @escaping @MainActor () -> Void = {}, also: (inout SpotChoices) -> Void = { _ in }) {
        let count = panel.columns
        let spots = spots ?? visible
        let changes = layout.filter { spots.indices.contains($0.index) }.map { (spots[$0.index], $0) }
        save(change) { next in
            for (entry, placement) in changes {
                if entry.cell(in: panel) != placement.cell { next.set(cell: placement.cell, of: entry.id, columns: count) }
                if entry.size != placement.size { next.set(size: placement.size, of: entry.id) }
            }
            also(&next)
        }
        land(selecting: id, ending: ending, landed: landed)
    }

    @discardableResult
    func save(_ change: PanelChange, _ edit: (inout SpotChoices) -> Void) -> Bool {
        let before = panelSnapshot
        rememberArrangement()
        do {
            try write(.spots) { edit(&$0.arrangement) }
        } catch {
            toast(.failure("Openspot could not save the spots. \(Self.reason(error))"))
            return false
        }
        tell(change, undoing: before)
        return true
    }

    private func land(selecting id: String, ending: () -> Void = {}, landed: @escaping @MainActor () -> Void = {}) {
        change(.move, {
            ending()
            rebuildEntries()
            if let place = visible.firstIndex(where: { $0.id == id }) { selected = place }
            carryHome()
        }, completion: landed)
    }
}
