import Foundation

extension SpotsModel {
    var target: Target? {
        if let entry = openEntry {
            return Target(entry: entry, item: openSheet?.targetItem)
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
        openSheet?.set(part, to: value)
        if part.closesOnSet { hidePanel() }
    }

    public func pressPart(_ part: SpotPart) {
        if !part.isPressable, let item = openSheet?.panel?.picks[part.id], let entry = openEntry { return pick(item, of: entry) }
        if part.isPressable, let sheet = openSheet, let words = sheet.panel?.tree.confirm(of: part.id) {
            return wait(words, of: sheet.spot.id) { [weak self, weak sheet] in if let sheet { self?.press(part, of: sheet) } }
        }
        press(part, of: openSheet)
    }

    private func press(_ part: SpotPart, of run: SpotRun?) {
        let closes = part.after == .close && part.act?.movesPanel != true
        let ended = startWait(closes ? part.wait : nil, of: run?.spot.id)
        if run?.press(part, closes: closes, ended: ended) == false { return ended() }
        if closes { closePanel(after: run) }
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

    public func run(_ action: CommandAction, on target: Target, in place: SheetPlace = .panel) {
        afterUndo(of: action, on: target) { [weak self] in self?.start(action, on: target, in: place) }
    }

    func afterUndo(of action: CommandAction, on target: Target, _ start: @escaping @MainActor () -> Void) {
        guard let words = action.confirm else { return start() }
        closeMenu()
        hidePanel(after: action.after)
        guard action.key == .remove, let row = target.item?.run, let run = runsByID[target.entry.id] else { return wait(words, of: target.entry.id, start) }
        run.list.leave(run: row)
        wait(words, of: target.entry.id, undo: { [weak self, weak run] in self?.asOnePress { run?.list.comeBack(run: row) } }) { [weak run] in
            run?.list.endLeave(run: row)
            start()
        }
    }

    func start(_ action: CommandAction, on target: Target, in place: SheetPlace = .panel) {
        use(target.entry.spot.id)
        noteRun()
        if action.kind == .fix {
            runChipFix()
        } else if action.kind == .settings {
            openSettings(at: .spotOf(target.entry.id))
        } else if action.kind == .showInStore {
            openStorePage(target.entry.id)
        } else if action.kind == .reset {
            let book = settingsBook
            Task { await book.reset(spot: target.entry.id) }
        } else if action == .peek {
            togglePeek()
        } else if case .act(let act, _) = action.kind {
            hidePanel()
            act.perform(on: runs.api, by: target.entry.spot) { [weak self] in self?.toast(.failure($0)) }
        } else if case .group = action.kind {
            return
        } else if action == .alias {
            openAlias(of: target)
        } else if action == .hide {
            hideSelectedRow()
        } else if case .take(let spot, let name) = action.kind, let files = target.files {
            if runsByID[spot]?.drop(files, as: name) == true { settleGive(on: spot) }
        } else if case .take(let spot, let name) = action.kind {
            let chip = target.chip.map { _ in target.entry.id }
            guard let value = target.thing,
                  let offer = entry(spot)?.spot.takingActions.first(where: { $0.name == name && $0.fits(value) }) else { return }
            give(value, to: spot, by: offer, while: { [weak self] in chip == nil || self?.attachments.selectedChip?.spot == chip }) { [weak self] failure in
                if let chip { self?.failAttachment(Failure(failure), of: chip) } else { self?.toast(.failure(failure)) }
            }
        } else if action.kind == .playback {
            peekPane.isPaused.toggle()
        } else if place.isDetached {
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
            hidePanel(after: action.after)
            runsByID[target.entry.id]?.pressKey(command, closes: action.after == .close)
        } else {
            let closes = action.after == .close
            guard target.entry.spot.takesHandlers, let run = runsByID[target.entry.id] else {
                if closes, let item = target.item { return pick(item, of: target.entry, action: action) }
                if closes { hidePanel() }
                return perform(action, on: target)
            }
            guard closes else { return perform(action, on: target) }
            run.start(action, item: target.item, ended: startWait(action.wait, of: target.entry.spot.id))
            closePanel(after: run)
        }
    }

    func showInPanel(_ form: ItemForm, of action: CommandAction, on target: Target) {
        afterShowing({ showWindow() }) { [weak self] in self?.show(.form(form), of: action, on: target, prefill: "") }
    }

    func hidePanel(after: AfterPress = .close) {
        if after == .close, isShown { host.dismiss() }
    }

    private func closePanel(after run: SpotRun?) {
        if isHubOpen { run?.showHeld() } else { hidePanel() }
    }

    func perform(_ action: CommandAction, on target: Target) {
        guard target.entry.spot.takesHandlers, let run = runsByID[target.entry.id] else {
            runsByID[target.entry.id]?.run(action, item: target.item)
            return
        }
        let wait = waitLine.start(action.wait, or: "Loading", on: target.item?.run)
        Task { [weak self] in
            let answer = await run.answer(to: action, item: target.item)
            self?.waitLine.end(wait)
            guard case .form(let form) = answer, let self, isShown else { return }
            show(.form(form), of: action, on: target, prefill: "")
        }
    }

    func ask(_ action: CommandAction, on target: Target, prefill: String = "", whileShown: Bool = false, _ call: @escaping @MainActor () async throws -> CallAnswer?) {
        let ask = UUID()
        pendingAsk = ask
        Task {
            do {
                guard let answer = try await call(), pendingAsk == ask else { return }
                pendingAsk = nil
                if whileShown, !isShown, case .form = answer { return }
                show(answer, of: action, on: target, prefill: prefill)
            } catch {
                if pendingAsk == ask { pendingAsk = nil }
                closeMenu()
                toast(.failure("\(action.title) failed. \(Self.reason(error))"))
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
            self.form = FormSession(draft: FormDraft(form: form, prefill: prefill), entry: target.entry, action: action, item: target.item, openedSheet: opensSheet)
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
            guard let page = runs.sheet(for: .shortcut), lastScan.offers(act, of: id) else { return false }
            return present(FlowSheet(spot: page, route: SettingRow.item(key, of: id), title: "Shortcut"))
        }
        if let field = entry.spot.settings.first(where: { $0.id == key && $0.isSecret }) {
            pushFirst(id, moving: true)
            let form = ItemForm(title: field.title, fields: [ItemForm.Field(name: key, label: field.title, type: .secret)])
            let action = CommandAction.secret(key, title: field.title)
            self.form = FormSession(draft: FormDraft(form: form), entry: entry, action: action, item: nil, openedSheet: true)
            return true
        }
        if let field = entry.spot.settings.first(where: { $0.id == key && !$0.options.isEmpty }) {
            pushFirst(id, moving: true)
            let options = field.options.map { SpotPart.Option(id: $0, title: $0) }
            let form = ItemForm(title: field.title, fields: [ItemForm.Field(name: key, label: field.title, type: .choice, value: runs.settings[id]?[key], options: options)])
            let action = CommandAction.option(key, title: field.title)
            self.form = FormSession(draft: FormDraft(form: form), entry: entry, action: action, item: nil, openedSheet: true)
            return true
        }
        let action = CommandAction(id: key, title: "Change \(key)", scope: .spot, after: .stay)
        ask(action, on: Target(entry: entry, item: nil), whileShown: true) { try await run.change(setting: key) }
        return true
    }

    public func chooseFormOption(_ item: SpotItem) {
        asOnePress {
            guard var draft = form?.draft else { return }
            if draft.tap(item.run) { form?.draft = draft; return submitForm() }
            if draft != form?.draft { form?.draft = draft }
        }
    }

    public func setFormValue(_ text: String, for name: String) {
        asOnePress {
            form?.draft.set(text, for: name)
        }
    }

    public func focusFormField(_ name: String?) {
        guard let draft = form?.draft, draft.focus.valid(name.map(FormStop.field)) != draft.focus.at else { return }
        asOnePress {
            form?.draft.focus(on: name.map(FormStop.field))
        }
    }

    public func cancelForm() {
        pendingAsk = nil
        guard let form else { return }
        if !form.openedSheet, form.route != nil, popPage() { return }
        self.form = nil
        if form.openedSheet || form.route != nil { closeSheet(moving: true) }
    }

    func showPageForm(_ form: ItemForm, of id: String) {
        let route = runsByID[id]?.route
        guard openSheetID == id || flow.current?.spot == id, let entry = entry(id), self.form == nil || self.form?.route != route else { return }
        let press = CommandAction(id: ScriptEntry.press.name, title: form.title)
        self.form = FormSession(draft: FormDraft(form: form), entry: entry, action: press, item: nil, openedSheet: route == nil, route: route)
    }

    public func submitForm() {
        guard let form, formSaving == nil else { return }
        asOnePress {
            if let missing = form.draft.missing { return toast(.failure("Enter a value for \(missing.label).")) }
            send(form, form.draft)
        }
    }

    private func keepOption(_ key: String, _ form: FormSession, _ draft: FormDraft) {
        let spot = form.entry.id
        do {
            let next = try files.config.change { $0.set(setting: key, of: spot, to: draft.values[key]) }
            self.form = nil
            closeSheet(moving: true)
            configChanged(.value(spot: spot, caller: nil), to: next)
        } catch {
            toast(.failure("\(form.action.title) failed. \(Self.reason(error))"))
        }
    }

    public func keep(secret value: String, key: String, of spot: String) async -> String? {
        if value.count < SecretStore.shortest {
            return "Openspot didn't keep this secret, because it is shorter than \(SecretStore.shortest) characters. Type the whole value."
        }
        if let failure = await Self.keep(value, key: key, of: spot, in: files.secrets) { return failure }
        configChanged(.value(spot: spot, caller: nil), to: kept)
        return nil
    }

    private func keepSecret(_ key: String, _ form: FormSession, _ draft: FormDraft) {
        let spot = form.entry.id
        let value = draft.values[key] ?? ""
        if !value.isEmpty, value.count < SecretStore.shortest {
            return toast(.failure("Openspot didn't keep this secret, because it is shorter than \(SecretStore.shortest) characters. Type the whole value."))
        }
        let secrets = files.secrets
        Task {
            if let failure = await Self.keep(value.isEmpty ? nil : value, key: key, of: spot, in: secrets) {
                return toast(.failure("\(form.action.title) failed. \(failure)"))
            }
            guard self.form?.id == form.id else { return }
            self.form = nil
            closeSheet(moving: true)
            configChanged(.value(spot: spot, caller: nil), to: kept)
        }
    }

    @concurrent
    private nonisolated static func keep(_ value: String?, key: String, of spot: String, in secrets: SecretStore) async -> String? {
        do {
            try secrets.keep(value, key: key, of: spot)
            return nil
        } catch {
            return reason(error)
        }
    }

    func send(_ form: FormSession, _ draft: FormDraft) {
        if case .secret(let key) = form.action.kind { return keepSecret(key, form, draft) }
        if case .option(let key) = form.action.kind { return keepOption(key, form, draft) }
        formSaving = "\(draft.form.wait ?? form.action.wait ?? "Saving")…"
        Task {
            defer { formSaving = nil }
            do {
                switch try await runsByID[form.entry.id]?.submit(form.action, item: form.item, draft: draft) {
                case .done? where self.form?.id == form.id:
                    self.form = nil
                    if form.openedSheet { closeSheet(moving: isShown) }
                    hidePanel(after: form.action.after)
                case .form(let next)? where self.form?.id == form.id:
                    let kept = FormDraft(form: next, after: self.form?.draft ?? draft)
                    self.form?.draft = kept
                default:
                    break
                }
            } catch {
                toast(.failure("\(form.action.title) failed. \(Self.reason(error))"))
            }
        }
    }
}
