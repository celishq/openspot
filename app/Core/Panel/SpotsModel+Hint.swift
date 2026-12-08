import Foundation
import Observation

extension SpotsModel {
    public var hint: String {
        if recording != nil { return KeyRow.hint(of: keyRows(of: .recording)) }
        if arranging == .full { return [arrangeHint, KeyRow.hint(of: keyRows(of: .arrange))].joined(separator: "   ") }
        if isArranging { return offPanelCount.map { "\($0)." } ?? "" }
        if spotDrop != nil { return "Nothing runs until you press ⌘⏎" }
        let escape = KeyRow.hint(of: [escapeRow])
        if let parts = openParts, !parts.showsRows || parts.drawsKeys {
            let hasActions = target.flatMap(actionMenu(on:)) != nil
            return parts.hint(escape: escapeWords, stopping: { openSheet?.pressStops == true && act(of: $0) != nil }, actions: hasActions)
        }
        if isChipMenu, let menu {
            let run = menu.putsFirst ? "⌥⏎ \(ActionMenu.alwaysFirst)" : menu.selectedRow.map { "⏎ \(menu.title(of: $0))" }
            return [run, "⇥ Next", "⌘, Settings", "Esc Leave"].compactMap { $0 }.joined(separator: "   ")
        }
        if let dryRun = dryRunRow.hint { return [dryRun, settingsRow.hint, "⌘K Actions"].compactMap { $0 }.joined(separator: "   ") }
        if let slashHint { return slashHint }
        if let soleHint { return soleHint }
        let keys = target.flatMap { target in
            actionMenu(on: target)?.hint(
                stopping: { row in runsByID[target.entry.id].map { $0.pressStops && $0.act(of: row, item: target.item) != nil } ?? false },
                second: [peekRow.hint, settingsRow.hint].compactMap { $0 }
            )
        } ?? escape
        let shown = selectedGlyphTitle.map { "\($0)  \(keys)" } ?? keys
        return attachmentHint.map { "\($0)   \(shown)" } ?? shown
    }

    var arrangeHint: String {
        guard let count = offPanelCount else { return "All your spots are on the panel." }
        if freeCells.isEmpty { return "The panel is full. Drop a spot on a card to swap them." }
        return "\(count). Drag \(shelf.offPanel.count == 1 ? "it" : "one") in to pin it."
    }

    private var offPanelCount: String? {
        guard !shelf.offPanel.isEmpty else { return nil }
        return shelf.offPanel.count == 1 ? "1 spot is off the panel" : "\(shelf.offPanel.count) spots are off the panel"
    }

    public func followHint() {
        guard !followsHint else { return }
        followsHint = true
        takePeek()
        takeHint()
    }

    func takeHint() {
        hintIsStale = false
        place(HintWords(withObservationTracking { hint } onChange: { [weak self] in
            MainActor.assumeIsolated { self?.staleHint() }
        }))
    }

    private func staleHint() {
        hintIsStale = true
        guard pressDepth == 0 else { return }
        Task { @MainActor [weak self] in
            guard let self, hintIsStale else { return }
            takePeek()
            takeHint()
        }
    }

    private func place(_ words: HintWords) {
        hintTakes += 1
        let onSheet = openSheetID != nil || spotDrop != nil
        guard words != (onSheet ? sheetHint : panelHint) else { return }
        let motion: PanelMotion? = isArranging || hintIsForArranging || incomingDrop.field != nil ? .fade : nil
        hintIsForArranging = isArranging
        let write = { [self] in if onSheet { sheetHint = words } else { panelHint = words } }
        switch (pressChange, motion) {
        case (.move, _), (.cut, nil): host.join(write)
        case (_, let motion?): change(motion, write)
        case (nil, nil): write()
        }
    }

    var selectedGlyphTitle: String? {
        guard openSheetID == nil, let entry = selectedEntry,
              placements.first(where: { $0.index == selected })?.size == .small
        else { return nil }
        return entry.state.title
    }
}
