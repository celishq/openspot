import Foundation
import Observation

extension SpotsModel {
    public var hint: String {
        if recording != nil { return KeyRow.hint(of: keyRows(of: .recording)) }
        if isHubOpen { return [arrangeHint, KeyRow.hint(of: keyRows(of: .arrange))].joined(separator: "   ") }
        if isArranging { return offPanelCount.map { "\($0)." } ?? "" }
        if spotDrop != nil { return "Nothing runs until you press ⌘⏎" }
        let escape = KeyRow.hint(of: [escapeRow])
        if isOnRequests, openSheetID == nil { return [requestHint, escape].compactMap { $0 }.joined(separator: "   ") }
        if let parts = openParts, !parts.showsRows || parts.drawsKeys {
            let hasActions = target.flatMap(actionMenu(on:)) != nil
            return parts.hint(escape: escapeWords, stopping: { act(of: $0) != nil }, actions: hasActions)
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
                stopping: { runsByID[target.entry.id]?.act(of: $0, item: target.item) != nil },
                second: [peekRow.hint, settingsRow.hint].compactMap { $0 }
            )
        } ?? escape
        let shown = selectedGlyphTitle.map { "\($0)  \(keys)" } ?? keys
        return attachmentHint.map { "\($0)   \(shown)" } ?? shown
    }

    private var requestHint: String? {
        let hints = [requests.requests.count > 1 ? "←→ Next request" : nil, requests.shown?.opens == true ? "⏎ Open" : nil].compactMap { $0 }
        return hints.isEmpty ? nil : hints.joined(separator: "   ")
    }

    var arrangeHint: String {
        guard let count = offPanelCount else { return "All your spots are on the panel." }
        if freeCells.isEmpty { return "The panel is full." }
        return "\(count). Pick one and press Space to put it on the panel."
    }

    private var offPanelCount: String? {
        guard offPanelSpots > 0 else { return nil }
        return offPanelSpots == 1 ? "1 spot is off the panel" : "\(offPanelSpots) spots are off the panel"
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
        let fades = isArranging || hintIsForArranging || incomingDrop.field != nil
        hintIsForArranging = isArranging
        let write = { [self] in if onSheet { sheetHint = words } else { panelHint = words } }
        if pressChange != nil {
            host.join(write)
        } else if fades {
            change(.fade, write)
        } else {
            write()
        }
    }

    var selectedGlyphTitle: String? {
        guard openSheetID == nil, let entry = selectedEntry,
              placements.first(where: { $0.index == selected })?.size == .small
        else { return nil }
        return entry.state.title
    }
}
