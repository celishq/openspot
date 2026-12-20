import CoreGraphics
import Foundation
import Observation

extension SpotsModel {

    public func sizes(of entry: Entry) -> [SpotSize] {
        entry.item == nil ? SpotSize.all : [entry.size]
    }

    public func arrange(at tab: HubTab = .spots) {
        asOnePress {
            if isPanelOverHub {
                returnToHub()
                host.showHub(true)
                show(tab: tab)
                return
            }
            guard !isHubOpen else { return }
            if openSheetID != nil { closeSheet(moving: false) }
            showWindow()
            if !hub.isPlaced { readColumns() }
            begin(.hub, at: tab)
        }
    }

    public func reopenHub(at tab: HubTab?) {
        arrange(at: tab ?? hub.tab)
    }

    public func flattenPane() {
        guard isHubOpen, !hub.isPaneFlat else { return }
        snap { hub.isPaneFlat = true }
    }

    @discardableResult
    public func raisePanel(still: CGImage? = nil) -> Bool {
        let isRaised = asOnePress {
            guard isHubOpen else { return false }
            leaveMenu()
            stopDragWait()
            hub.settlePane()
            saveColumns()
            snap {
                isPanelOverHub = true
                arranging = nil
                tip = nil
                gesture = nil
                landing = nil
                carry = nil
                pointerMove = nil
                selection = .card(0)
                hub.paneStill = still
                forgetArrangements()
                updateVisible()
            }
            takePanePreview()
            return true
        }
        if isRaised { host.stow(false) }
        return isRaised
    }

    public func returnToHub() {
        guard isPanelOverHub else { return }
        panelWillHide()
    }

    func lowerPanel() {
        if openSheetID != nil { closeSheet(moving: false) }
        if form != nil { form = nil }
        snap {
            isPanelOverHub = false
            hub.paneStill = nil
            hub.isPaneFlat = false
            arranging = .hub
            query = ""
            selection = .card(0)
            forgetArrangements()
            updateVisible()
        }
        takePanePreview()
        host.stow(true)
    }

    private func begin(_ mode: ArrangeMode, at tab: HubTab = .spots) {
        asOnePress {
            guard openSheetID == nil else { return }
            leaveMenu()
            missedSearch.drop()
            if mode == .hub { openHubStore() }
            letGo = nil
            change(mode == .hub ? nil : .move) {
                arranging = mode
                query = ""
                forgetArrangements()
                updateVisible()
            }
            if mode == .hub {
                openHub(at: tab)
                if hub.isFilled { hub.isFilled = false }
                if hub.isPaneFlat { hub.isPaneFlat = false }
                host.showHub(true)
                host.stow(true)
                host.nextFrame { [self] in fillHub() }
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

    public func closeHub() {
        asOnePress {
            if isPanelOverHub { return leaveHubUnder() }
            guard isHubOpen else { return }
            endArranging(moving: false, showsPanel: false)
        }
    }

    private func leaveHubUnder() {
        isPanelOverHub = false
        hub.paneStill = nil
        hub.close()
        host.showHub(false)
        closeHubData()
        readHubAhead()
    }

    private func closeHubData() {
        hubStore?.dismissAsk()
        hubStore = nil
        if settingsBook.isOpen { settingsBook.closed() }
    }

    public func endArranging(moving: Bool = true, showsPanel: Bool = true) {
        asOnePress {
            guard isArranging else { return }
            stopDragWait()
            let wasHub = isHubOpen
            if wasHub {
                hub.settlePane()
                saveColumns()
                hub.close()
                host.showHub(false)
                if showsPanel { host.stow(false) }
            }
            leave(motion: moving && !wasHub ? .move : nil, wasHub: wasHub)
            if wasHub, !showsPanel, isShown { host.dismiss() }
        }
    }

    private func leave(motion: PanelMotion?, wasHub: Bool) {
        change(motion) { [self] in
            arranging = nil
            tip = nil
            gesture = nil
            landing = nil
            carry = nil
            pointerMove = nil
            selection = .card(0)
            forgetArrangements()
            if !isPanelOverHub { closeHubData() }
            updateVisible()
        }
        takePanePreview()
        if wasHub { readHubAhead() }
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
            if let place = visible.firstIndex(where: { $0.id == id }) { selection = .card(place) }
            carryHome()
        }, completion: landed)
    }
}
