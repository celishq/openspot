import Foundation

extension SpotsModel {
    var target: Target? {
        if let entry = openEntry {
            return Target(entry: entry, item: openSheet?.targetItem, of: openSheet)
        }
        guard let entry = selectedEntry else { return nil }
        if let item = entry.item, let list = self.entry(entry.spot.id) { return Target(entry: list, item: item) }
        return Target(entry: entry, item: nil)
    }

    func openSheet(on key: ActionKey) -> Bool {
        guard let id = spot(openedBy: key) else { return key == Self.settingsKey && openFocusSettings() }
        guard openSheetID == nil else { return false }
        bringPanel()
        pushFirst(id, moving: true)
        return true
    }

    func spot(openedBy key: ActionKey) -> String? {
        let chosen = arrangement.spot(openedBy: key, over: defaultArrangement).flatMap { id in entry(id) == nil ? nil : id }
        return chosen
    }

    static let settingsKey = ActionKey(name: ",", isCommand: true)

    func openFocusSettings() -> Bool {
        if openSourceSettings() { return true }
        guard let entry = target?.entry, hasSettings(entry) else { return openSettings() }
        return openSettings(at: .spotOf(entry.id))
    }

    nonisolated static func editsText(_ key: ActionKey) -> Bool {
        key.isCommand && !key.isShift && ["a", "c", "v", "x", "z"].contains(key.name)
    }

    func handleRowsPanelKey(_ key: ActionKey, _ panel: SheetParts) -> Bool {
        if let part = panel.selectedPart { return handleFocusKey(key, part) }
        if key == ActionKey(name: "up"), openItems?.isOnFirstLine != false { return openSheet?.leaveRows(upward: true) == true }
        guard key == ActionKey(name: "down"), openItems?.isOnLastLine != false else { return false }
        return openSheet?.leaveRows() == true
    }

    func handleFocusKey(_ key: ActionKey, _ part: SpotPart) -> Bool {
        switch key {
        case ActionKey(name: "up"), ActionKey(name: "down"):
            let moved = openSheet?.movePartLine(by: key.name == "up" ? -1 : 1) ?? false
            return moved || !part.isEditable
        case ActionKey(name: "up", isCommand: true), ActionKey(name: "down", isCommand: true):
            return openSheet?.focusPartEdge(last: key.name == "down") ?? false
        case ActionKey(name: "left"), ActionKey(name: "right"):
            guard !part.isEditable else { return false }
            let step = key.name == "left" ? -1 : 1
            if case .slider(let level, let low, let high) = part.control {
                let next = min(max(level + Double(step) * max((high - low) / 20, 1), low), high)
                setPart(part, to: String(Int(next.rounded())))
            } else {
                openSheet?.movePart(by: step)
            }
        case ActionKey(name: "left", isCommand: true), ActionKey(name: "right", isCommand: true):
            guard !part.isEditable else { return false }
            let last = key.name == "right"
            if case .slider(_, let low, let high) = part.control {
                setPart(part, to: String(Int((last ? high : low).rounded())))
            } else {
                openSheet?.movePart(by: last ? 1 : -1, toEdge: true)
            }
        case ActionKey(name: "return"), ActionKey(name: " "):
            guard !part.isEditable else { return false }
            useSelected(part)
        default:
            return false
        }
        return true
    }

    private func useSelected(_ part: SpotPart) {
        switch part.control {
        case .shortcut: toggleRecording(part)
        case .toggle(let on): setPart(part, to: on ? "false" : "true")
        case .menu: openSheet?.openMenu(of: part)
        case .slider: break
        default: pressPart(part)
        }
    }

    public func focusPart(_ part: SpotPart) {
        openSheet?.focusPart(part.id)
    }

    public func setPart(_ part: SpotPart, to value: String) {
        if let id = openSheetID { set(part, of: id, to: value, in: .sheet(id)) }
    }

    public func pressPart(_ part: SpotPart) {
        asOnePress {
            if let id = openSheetID { press(part, of: id, in: .sheet(id)) }
        }
    }

    @discardableResult
    public func openEdit(of entry: Entry) -> Bool {
        let spot = entry.spot
        guard entry.item == nil, spot.host == nil || spot.fault != nil, !spot.isBuiltIn, !folder.isCore(spot),
              let sheet = runs.editSheet(of: spot, isOwn: !folder.isCore(spot))
        else { return false }
        pushFirst(sheet.spot.id, moving: true)
        return true
    }

    public func run(_ action: CommandAction, on target: Target) {
        afterUndo(of: action, on: target) { [weak self] in self?.start(action, on: target) }
    }

    func afterUndo(of action: CommandAction, on target: Target, _ start: @escaping @MainActor () -> Void) {
        guard let words = action.confirm else { return start() }
        closeMenu()
        hidePanel(after: Press(action, on: target.item).after)
        guard action.key == .remove, let row = target.item?.run, let run = runsByID[target.entry.id] else { return wait(words, of: target.entry.id, start) }
        run.list.leave(run: row)
        wait(words, of: target.entry.id, undo: { [weak self, weak run] in self?.asOnePress { run?.list.comeBack(run: row) } }) { [weak run] in
            run?.list.endLeave(run: row)
            start()
        }
    }

    func start(_ action: CommandAction, on target: Target) {
        let action = action.acting(on: target.picked)
        use(target.entry.spot.id)
        noteRun()
        if !action.next.isEmpty {
            startInTurn(action, on: target)
        } else if action.kind == .fix {
            runChipFix()
        } else if action.kind == .settings {
            openSettings(at: .spotOf(target.entry.id))
        } else if action.kind == .showInStore {
            openStorePage(target.entry.id)
        } else if action.kind == .reset {
            let book = settingsBook
            Task { await book.reset(spot: target.entry.id) }
        } else if action == .peek {
            togglePeek(of: target.home == .float ? target.entry.id : openSheetID, in: target.home)
        } else if case .act(let act, _) = action.kind {
            close(on: Press(action), shutsHub: true) {
                act.perform(on: runs.api, by: target.entry.spot) { [weak self] in self?.toast(.failure($0)) }
            }
        } else if case .group = action.kind {
            return
        } else if action == .alias {
            openAlias(of: target)
        } else if action == .hide {
            hideSelectedRow()
        } else if case .take(let spot, let name) = action.kind, let files = target.files {
            give(files, to: spot, as: name)
        } else if case .take(let spot, let name) = action.kind {
            let chip = target.chip.map { _ in target.entry.id }
            guard let value = target.thing,
                  let offer = entry(spot)?.spot.takingActions.first(where: { $0.name == name && $0.fits(value) }) else { return }
            give(value, to: spot, by: offer, while: { [weak self] in chip == nil || self?.attachments.stack.selectedChip?.spot == chip }) { [weak self] failure in
                if let chip { self?.failAttachment(Failure(failure), of: chip) } else { self?.toast(.failure(failure)) }
            }
        } else if action.kind == .playback {
            peekPane.isPaused.toggle()
        } else if case .sort(let key) = action.kind {
            sortRows(of: target.entry.id, by: key)
        } else if target.home == .float {
            if target.entry.spot.takesHandlers, let run = runsByID[target.entry.id] {
                Task { [weak self] in
                    guard case .form(let form) = await run.answer(to: action, item: target.item), let self else { return }
                    showInPanel(form, of: action, on: target)
                }
            } else {
                runsByID[target.entry.id]?.run(action, item: target.item)
            }
        } else if action.kind == .history {
            showHistory(of: target.entry.spot)
        } else if action == .open {
            presentSheet(of: target.entry.id)
        } else if case .command(let command) = action.kind {
            let press = Press(action)
            close(on: press, shutsHub: true) { runsByID[target.entry.id]?.pressKey(command, as: press) }
        } else {
            let press = Press(action, on: target.item)
            guard target.entry.spot.takesHandlers, let run = runsByID[target.entry.id] else {
                if press.closes, let item = target.item { return pick(item, of: target.entry, action: action) }
                hidePanel(after: press.after)
                return perform(action, on: target)
            }
            guard press.closes else { return perform(action, on: target) }
            close(on: press) { run.run(action, item: target.item, as: press) }
        }
    }

    private func startInTurn(_ action: CommandAction, on target: Target) {
        guard let run = runsByID[target.entry.id] else { return }
        let wait = waitLine.start(action.wait, or: "Loading", on: target.item?.run)
        Task { [weak self] in
            let answer = await run.answer(to: action, item: target.item, untilDone: true)
            guard let self else { return }
            waitLine.end(wait)
            switch answer {
            case .form(let form) where isShown && !isHubOpen && target.home == .panel: show(.form(form), of: action, on: target, prefill: "")
            case .form(let form): showInPanel(form, of: action, on: target)
            case .stopped: break
            default: startNext(after: action, on: target)
            }
        }
    }

    func startNext(after action: CommandAction, on target: Target) {
        guard let next = action.next.first else { return }
        asOnePress { run(next.then(Array(action.next.dropFirst())), on: Target(entry: target.entry, item: target.item, in: target.home)) }
    }

    func showInPanel(_ form: ItemForm, of action: CommandAction, on target: Target) {
        let opensPanel = !isShown || isHubOpen
        let present: @MainActor @Sendable () -> Void = { [weak self] in
            guard let self else { return }
            show(.form(form), of: action, on: target, prefill: "")
            if opensPanel, let session = self.form { panelOpener = .form(session.id) }
        }
        guard opensPanel, !isHubOpen else { return afterShowing({ showWindow() }, present) }
        asOnePress {
            showWindow()
            present()
        }
    }

    func hidePanel(after: AfterPress = .close) {
        if after == .close, isShown { host.dismiss() }
    }

    func perform(_ action: CommandAction, on target: Target) {
        guard target.entry.spot.takesHandlers, let run = runsByID[target.entry.id] else {
            runsByID[target.entry.id]?.run(action, item: target.item)
            return
        }
        let wait = waitLine.start(action.wait, or: "Loading", on: target.item?.run)
        let end = end(of: Press(action, on: target.item))
        Task { [weak self] in
            let answer = await run.answer(to: action, item: target.item)
            self?.waitLine.end(wait)
            guard let self, isShown else { return }
            if case .form(let form) = answer { return show(.form(form), of: action, on: target, prefill: "") }
            if answer == .done { close(at: end) }
        }
    }

    func ask(_ action: CommandAction, on target: Target, prefill: String = "", whileShown: Bool = false, _ call: @escaping @MainActor () async throws -> CallAnswer?) {
        let ask = UUID()
        formPane.pendingAsk = ask
        Task {
            do {
                guard let answer = try await call(), formPane.pendingAsk == ask else { return }
                formPane.pendingAsk = nil
                if whileShown, !isShown, case .form = answer { return }
                show(answer, of: action, on: target, prefill: prefill)
            } catch {
                if formPane.pendingAsk == ask { formPane.pendingAsk = nil }
                closeMenu()
                toast(.failure("\(action.title) failed. \(SpotError.reason(of: error))"))
            }
        }
    }

    func show(_ answer: CallAnswer, of action: CommandAction, on target: Target, prefill: String) {
        let id = target.entry.id
        switch answer {
        case .form(let form):
            closeMenu()
            let opensSheet = openSheetID != id
            if opensSheet { pushFirst(id, moving: isShown, source: selectedEntry.flatMap { $0.spot.id == id ? $0.id : nil }) }
            self.form = FormSession(draft: FormDraft(form: form, prefill: prefill), entry: target.entry, action: action, item: target.item, back: opensSheet ? .sheet : .stay, page: FlowSheet(spot: id, route: opensSheet ? nil : runsByID[id]?.route))
        case .shown where target.entry.spot.kind.opensSheet:
            if openSheetID != id { pushFirst(id, moving: isShown) }
        case .shown, .done:
            hidePanel(after: action.after)
        case .moved, .stopped:
            break
        }
    }

    public func changeSetting(_ key: String, of id: String) -> Bool {
        guard let entry = entry(id), let run = runsByID[id] else { return false }
        if let act = GlobalKey.Act(setting: key) {
            guard let page = runs.sheet(for: .shortcut), loaded.result.offers(act, of: id) else { return false }
            return present(FlowSheet(spot: page, route: SettingRow.item(key, of: id), title: "Shortcut"))
        }
        if let field = entry.spot.settings.first(where: { $0.id == key && $0.isSecret }) {
            pushFirst(id, moving: true)
            let form = ItemForm(title: field.title, fields: [ItemForm.Field(name: key, label: field.title, type: .secret)])
            let action = CommandAction.secret(key, title: field.title)
            self.form = FormSession(draft: FormDraft(form: form), entry: entry, action: action, item: nil, back: .sheet, page: FlowSheet(spot: id))
            return true
        }
        if let field = entry.spot.settings.first(where: { $0.id == key && !$0.options.isEmpty }) {
            pushFirst(id, moving: true)
            let options = field.options.map { SpotPart.Option(id: $0, title: $0) }
            let form = ItemForm(title: field.title, fields: [ItemForm.Field(name: key, label: field.title, type: .choice, value: runs.settings[id]?[key], options: options)])
            let action = CommandAction.option(key, title: field.title)
            self.form = FormSession(draft: FormDraft(form: form), entry: entry, action: action, item: nil, back: .sheet, page: FlowSheet(spot: id))
            return true
        }
        let action = CommandAction(id: key, title: "Change \(key)", scope: .spot, after: .stay)
        ask(action, on: Target(entry: entry, item: nil), whileShown: true) { try await run.change(setting: key) }
        return true
    }
}
