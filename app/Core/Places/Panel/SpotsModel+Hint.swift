import Foundation
import Observation

extension SpotsModel {
    public var hint: HintWords {
        if recording != nil { return KeyRow.hint(of: keyRows(of: .recording)) }
        if isHubOpen { return HintWords([HintWords.Group(key: nil, words: arrangeHint)] + KeyRow.hint(of: keyRows(of: .arrange)).groups) }
        if isArranging { return HintWords(offPanelCount.map { [HintWords.Group(key: nil, words: "\($0).")] } ?? []) }
        if spotDrop != nil { return HintWords("Nothing runs until you press ⌘⏎") }
        let escape = [escapeRow.group].compactMap { $0 }
        if let parts = openParts, !parts.showsRows || parts.drawsKeys {
            let hasActions = target.flatMap(actionMenu(on:)) != nil
            return parts.hint(escape: escapeWords, stopping: { act(of: $0) != nil }, actions: hasActions, peek: peekRow(of: openSheetID).group)
        }
        if isChipMenu, let menu {
            let run = menu.putsFirst ? HintWords.Group(key: "⌥⏎", words: ActionMenu.alwaysFirst) : menu.selectedRow.map { HintWords.Group(key: "⏎", words: menu.title(of: $0)) }
            return HintWords([run].compactMap { $0 } + [HintWords.Group(key: "⇥", words: "Next"), HintWords.Group(key: "⌘,", words: "Settings"), HintWords.Group(key: "Esc", words: "Leave")])
        }
        if let slashHint { return HintWords([slashHint]) }
        if let mainHint { return HintWords(withCardKeys(mainHint)) }
        let keys = withCreateKey(withCardKeys(target.flatMap { target in
            actionMenu(on: target).map { selectHint(of: target) + $0.groups(
                stopping: { runsByID[target.entry.id]?.act(of: $0, item: target.item) != nil },
                second: [peekRow(of: openSheetID).group, settingsRow.group].compactMap { $0 }
            ) }
        } ?? escape))
        return HintWords([attachmentHint].compactMap { $0 } + (selectedGlyphTitle.map { HintWords($0).groups } ?? []) + keys)
    }

    private func withCreateKey(_ groups: [HintWords.Group]) -> [HintWords.Group] {
        guard menu == nil, let action = createAction else { return groups }
        return [HintWords.Group(key: "⏎", words: action.title)] + groups.filter { $0.words != action.title }
    }

    var arrangeHint: String {
        guard let count = offPanelCount else { return "All your spots are on the panel." }
        if openRows.freeCells.isEmpty { return PanelPlace.fullWords }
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

    var hintLead: [String] {
        guard menu == nil, recording == nil, !isHubOpen, let run = selectedCardRun, run.state.face.places.contains(.hint) else { return [] }
        return run.state.face.words(in: .hint, page: run.stackPage)
    }

    func takeHint() {
        hintIsStale = false
        place(withObservationTracking { HintWords(hint.groups, lead: hintLead) } onChange: { [weak self] in
            MainActor.assumeIsolated { self?.staleHint() }
        })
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
              selectedPlacement?.size == .small
        else { return nil }
        return entry.state.title
    }
}
