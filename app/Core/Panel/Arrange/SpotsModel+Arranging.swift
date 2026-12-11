import Foundation
import Observation

extension SpotsModel {

    public func sizes(of entry: Entry) -> [SpotSize] {
        entry.item == nil ? SpotSize.all : [entry.size]
    }

    public func arrange(at tab: LibraryTab = .library) {
        asOnePress {
            if libraryDock == .leavingPane { flyHome(moving: false) }
            guard !isLibraryOpen else { return }
            if openSheetID != nil { closeSheet(moving: false) }
            showWindow()
            readColumns()
            readPlace()
            begin(.library, at: tab)
        }
    }

    public func focusLibrary() -> Bool {
        guard isLibraryOpen else { return false }
        host.focusLibrary()
        return true
    }

    private func begin(_ mode: ArrangeMode, at tab: LibraryTab = .library) {
        asOnePress {
            guard openSheetID == nil else { return }
            leaveMenu()
            missedSearch.drop()
            if mode == .library { openLibraryStore() }
            change(mode == .library ? nil : .move) {
                arranging = mode
                query = ""
                forgetArrangements()
                updateVisible()
            }
            if mode == .library {
                openLibrary(at: tab)
                endUndock()
                let isPlaced = library.isPlaced
                if library.fill != .light { library.fill = .light }
                if isPlaced { dock() }
                host.showLibrary(true)
                if !isPlaced { host.nextFrame { [self] in dock() } }
                host.nextFrame { [self] in fillLibrary() }
            }
            hideAttachments()
        }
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
            guard isArranging, libraryDock != .leavingPane else { return }
            stopDragWait()
            let wasLibrary = isLibraryOpen
            let wasDocked = libraryDock != .away
            var next = LibraryDock.away
            if wasLibrary {
                library.settlePane()
                saveColumns()
                savePlace()
                next = undock()
                library.close()
            }
            switch next {
            case .leavingPane where moving:
                snap { libraryDock = .leavingPane }
                host.raise()
                host.nextFrame { [self] in flyHome() }
            case .movingOut where moving:
                goHome()
            default:
                if wasLibrary { host.showLibrary(false) }
                leave(to: next == .away ? .away : .movingOut, motion: moving ? (wasDocked ? .fade : .move) : nil, wasLibrary: wasLibrary)
                if wasLibrary, wasDocked { host.stow(false) }
            }
        }
    }

    private func fillLibrary() {
        asOnePress {
            guard isLibraryOpen, library.fill == .light else { return }
            snap { library.fill = .built }
            host.nextFrame { [self] in showFill() }
        }
    }

    private func showFill() {
        asOnePress {
            guard isLibraryOpen, library.fill == .built else { return }
            change(.fade) { library.fill = .shown }
        }
    }

    private func flyHome(moving: Bool = true) {
        asOnePress {
            guard libraryDock == .leavingPane else { return }
            host.showLibrary(false)
            leave(to: .movingOut, motion: moving ? .dock(isOpen: false) : nil, wasLibrary: true)
            host.stow(false)
        }
    }

    private func goHome() {
        host.showLibrary(false)
        leave(to: .movingOut, motion: .dock(isOpen: false), wasLibrary: true)
    }

    private func leave(to leaving: LibraryDock, motion: PanelMotion?, wasLibrary: Bool) {
        dockFlights += 1
        let flight = dockFlights
        change(motion, {
            if libraryDock != leaving { libraryDock = leaving }
            arranging = nil
            tip = nil
            gesture = nil
            landing = nil
            carry = nil
            pointerMove = nil
            selected = 0
            forgetArrangements()
            libraryStore = nil
            if settingsBook.isOpen { settingsBook.closed() }
            updateVisible()
        }, completion: { [self] in if flight == dockFlights { endUndock() } })
        takePanePreview()
        if wasLibrary { readLibraryAhead() }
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
        saveLayout(layout, as: .move, selecting: id)
    }

    public func prefer(_ size: SpotSize, for id: String) {
        guard let index = visible.firstIndex(where: { $0.id == id }), placements.indices.contains(index),
              let layout = panel.moved(index, to: placements[index].cell, size: size, in: placements) else { return }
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
            if !visible.indices.contains(selected) { selected = 0 }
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
                if entry.size != placement.size { next.set(size: placement.size, of: entry.id) }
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
            if let place = visible.firstIndex(where: { $0.id == id }) { selected = place }
            carryHome()
        }, completion: landed)
    }
}
