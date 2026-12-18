import Foundation

extension SpotsModel {
    public func press(_ key: GlobalKey) {
        asOnePress {
            use(key.spot)
            let turns = turns(of: key)
            if turns.count > 1 { return run(turns, of: key.spot) }
            if let words = confirmWords(of: key) { return wait(words, of: key.spot) { [weak self] in self?.run(key) } }
            run(key)
        }
    }

    private func turns(of key: GlobalKey) -> [Manifest.Action] {
        guard let spot = runsByID[key.spot]?.spot else { return [] }
        return assignedKeys.turns(of: key.item, at: key.trigger).compactMap { turn in
            spot.commands.first { turn.act == .command($0.id) }
        }
    }

    private func run(_ turns: [Manifest.Action], of id: String) {
        guard let run = runsByID[id], let first = turns.first else { return }
        run.pressKey(first.id, values: turns.compactMap(\.value))
        flash(.symbol(run.spot.symbol))
    }

    private func confirmWords(of key: GlobalKey) -> String? {
        guard case .command(let command) = key.act else { return nil }
        return runsByID[key.spot]?.spot.commands.first { $0.id == command }?.confirm
    }

    func showDryRun(of id: String) {
        guard let run = runsByID[id], !run.isFloating else { return }
        closeMenu()
        if !isShown { showWindow() }
        if openSheetID != id { pushFirst(id, moving: isShown, isDryRun: true) }
    }

    var dryRunWords: String? {
        guard let id = openSheetID else { return nil }
        return runsByID[id]?.dryRun?.title
    }

    func runOpenDryRun() -> Bool {
        guard let id = openSheetID, let run = runsByID[id], run.dryRun != nil else { return false }
        run.runDryRun()
        return true
    }

    private func run(_ key: GlobalKey) {
        if key.act == .open { return entry(key.spot).map(open(byKey:)) ?? () }
        guard case .command(let command) = key.act else { return float(key.spot) }
        guard let run = runsByID[key.spot] else { return }
        run.pressKey(command)
        flash(run.spot.icon(of: command))
    }

    private func flash(_ icon: Icon) {
        flashIcon = icon
        flashWatch.after(flashPause, leeway: .zero) { [weak self] in self?.flashIcon = nil }
    }

    private func open(byKey entry: Entry) {
        guard entry.mainCommand == nil else { return run(entry) }
        if entry.kind.opensSheet { endFlow() }
        press(entry.id)
    }

    public func menuBarIcon(during toast: ToastKind?) -> Icon? {
        flashIcon ?? toast?.symbol.map(Icon.symbol)
    }

    public var isMenuBarLit: Bool {
        runningSummary == nil && (toasts.isShown || flashIcon != nil)
    }

    public func moveSelection(dx: Int, dy: Int, toEdge: Bool = false) {
        guard !isOnAlerts else { return moveFromAlerts(dx: dx, dy: dy) }
        guard let selected = selection.card, placements.contains(where: { $0.index == selected }) else { return selection = firstCard }
        if dy < 0, showsAlerts, toEdge || panel.neighbour(of: selected, in: placements, dx: 0, dy: dy) == nil { return selection = .alerts }
        var target = selected
        while let next = panel.neighbour(of: target, in: placements, dx: dx, dy: dy) {
            target = next
            if !toEdge { break }
        }
        if !toEdge, target == selected, let far = panel.wrapped(of: target, in: placements, dx: dx, dy: dy) { target = far }
        if target != selected { selection = .card(target) }
    }

    var firstCard: PanelSelection {
        showsAlerts ? .alerts : .card(panel.first(in: placements) ?? 0)
    }

    public var selectedIsSlider: Bool {
        selectedEntry?.kind == .slider
    }

    public func adjustSelected(by delta: Double) {
        guard let entry = selectedEntry, entry.kind == .slider else { return }
        runsByID[entry.id]?.setLevel((entry.state.level ?? 0) + delta)
    }

    public var dimsField: Bool {
        isMenuOpen && openSheetID != nil
    }

    public func focus(ofCard index: Int) -> CardFocus {
        index == selection.card && openSheetID == nil && isMenuGrown && !isChipMenu ? .focused : .none
    }

    public func tap(_ id: String) {
        asOnePress {
            guard !menuOwnsPointer, let position = visible.firstIndex(where: { $0.id == id }) else { return }
            if shownPage == .look, isLookPinned { return }
            selection = .card(position)
            if shownPage == .look, visible[position].item == nil { return change(.fade) { pickLookCard(id) } }
            if isHubOpen, visible[position].item == nil { return openPage(ofSpot: id) }
            guard !isArranging else { return }
            guard openSheetID == nil else { return runSelectedItem() }
            runShown(visible[position])
        }
    }

    public func setLevel(_ id: String, to value: Double) {
        use(id)
        runsByID[id]?.setLevel(value)
    }

    public func setCardPart(_ id: String, _ part: String, to value: String?) {
        use(id)
        runsByID[id]?.setCardPart(part, to: value)
    }

    public func runSelected() {
        guard !isArranging else { return }
        if openSheetID != nil {
            runSelectedItem()
            return
        }
        guard !isOnAlerts else { return }
        guard let entry = selectedEntry else { return }
        runShown(entry)
    }

    private func runShown(_ entry: Entry) {
        if openWaiting(entry) { return }
        if content == .slash, entry.role == .command { return launch(entry, with: slash?.text ?? "") }
        run(seen: entry)
    }

    func run(seen entry: Entry) {
        if entry.role == .answer, let spotRun = runsByID[entry.spot.id], spotRun.isAnswering {
            spotRun.afterAnswers { [weak self] in
                guard let self, let next = selectedEntry, next.role == .answer, next.spot.id == entry.spot.id else { return }
                run(next)
            }
            return
        }
        run(entry)
    }

    public func press(_ id: String) {
        asOnePress {
            guard let entry = entry(id), !openWaiting(entry) else { return }
            use(id)
            if let run = runsByID[id], run.awaitsAnswer {
                run.afterAnswer { [weak self] in self?.press(id) }
                return
            }
            guard entry.kind.opensSheet else {
                run(entry)
                return
            }
            guard !entry.spot.opensToKeys else {
                openSettings(at: .spotOf(id))
                return
            }
            presentSheet(of: id) { showWindow() }
        }
    }




    private var isOnPanel: Bool {
        menu == nil && form == nil && openSheetID == nil && !isArranging
    }


    public func run(_ entry: Entry) {
        use(entry.spot.id)
        missedSearch.drop()
        if entry.spot.id == SettingsBook.searchSpot.id, let item = entry.item {
            openSettings(at: SettingsBook.place(of: item))
            return
        }
        if let item = entry.item, let list = self.entry(entry.spot.id) {
            if item.records, openSheetID != list.id {
                pushFirst(list.id, moving: true)
            }
            pick(item, of: list)
            return
        }
        if let run = runsByID[entry.id], run.awaitsAnswer {
            run.afterAnswer { [weak self] in self?.run(entry) }
            return
        }
        switch entry.spot.mainAct {
        case .toggle:
            runsByID[entry.id]?.pressCard()
        case .command where openSheetID == entry.id, .sheet where openSheetID == entry.id:
            closeSheet(moving: true)
        case .command(let command):
            runMain(command, of: entry)
        case .sheet:
            pushFirst(entry.id, moving: true)
        case .none:
            break
        }
    }

    public func hasSettings(_ entry: Entry) -> Bool {
        entry.item == nil && entry.spot.rows != nil
    }

    var mainHint: String? {
        guard openSheetID == nil, let entry = selectedEntry, entry.item == nil, case .command(let command) = entry.spot.mainAct else { return nil }
        return ["⏎ \(entry.spot.commands.first?.title ?? command)", settingsRow.hint, "⌘K Actions"].compactMap { $0 }.joined(separator: "   ")
    }

    private func runMain(_ command: String, of entry: Entry) {
        if let typed = entry.spot.commands.first(where: { $0.id == command }), typed.lacksInput {
            let action = CommandAction.command(typed)
            return show(.form(typed.itemForm(title: action.title)), of: action, on: Target(entry: entry, item: nil), prefill: "")
        }
        let key = assignedKeys.all.first { $0.spot == entry.id && $0.act == .command(command) }
            ?? GlobalKey(spot: entry.id, act: .command(command), trigger: .shake)
        if let words = confirmWords(of: key) {
            hidePanel(after: .close)
            return wait(words, of: entry.id) { [weak self] in self?.run(key) }
        }
        hidePanel(after: entry.spot.commands.first { $0.id == command }.map(CommandAction.command)?.after ?? .close)
        run(key)
    }

    public var menuBarMarks: [(id: String, mark: MenuBarMark)] {
        runs.menuBarMarks
    }

    public var runningSummary: String? {
        runs.runningSummary
    }

    public func openRunning() -> Bool {
        guard let id = runs.runningSpot else { return false }
        let spot = { self.visible.firstIndex { $0.id == id } }
        if isShown, openSheetID == nil, let running = spot(), running == selection.card {
            host.dismiss()
            return true
        }
        closeSheet(moving: isShown)
        showWindow()
        if let spot = spot() { selection = .card(spot) }
        return true
    }

    public func act(of part: SpotPart) -> ScriptCall? {
        openSheet?.act(of: part)
    }

    public func act(of row: ActionMenu.Row) -> ScriptCall? {
        menuTarget.flatMap { runsByID[$0.entry.id]?.act(of: row, item: $0.item) }
    }

    public func openFromMenuBar(_ id: String) {
        if isShown { host.dismiss() }
        float(id, isHung: true)
    }
}
