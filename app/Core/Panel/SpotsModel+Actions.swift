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
        guard let id = spot(openedBy: key) else { return key == Self.settingsKey && openSettings() }
        guard openSheetID == nil || place(ofSheet: id) == .window else { return false }
        endEditing(moving: false)
        pushFirst(id, moving: true)
        return true
    }

    func spot(openedBy key: ActionKey) -> String? {
        let chosen = arrangement.spot(openedBy: key, over: defaultArrangement).flatMap { id in entry(id) == nil ? nil : id }
        return chosen
    }

    static let settingsKey = ActionKey(name: ",", isCommand: true)

    static func editsText(_ key: ActionKey) -> Bool {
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
        if part.closesOnSet, isShown { host.dismiss() }
    }

    public func pressPart(_ part: SpotPart) {
        openSheet?.press(part)
        if part.after == .close, isShown, openSheet?.spot.takesHandlers != true { host.dismiss() }
    }

    @discardableResult
    public func openEdit(of entry: Entry) -> Bool {
        let spot = entry.spot
        guard entry.item == nil, spot.fault == nil, spot.host == nil, !spot.isBuiltIn, !folder.isCore(spot),
              let sheet = runs.editSheet(of: spot, isOwn: !folder.isCore(spot))
        else { return false }
        pushFirst(sheet.spot.id, moving: true)
        return true
    }

    public func run(_ action: CommandAction, on target: Target, in place: SheetPlace = .panel) {
        noteRun()
        if action.kind == .fix {
            runChipFix()
        } else if action == .peek {
            togglePeek()
        } else if case .act(let act, _) = action.kind {
            perform(act, by: target.entry.spot)
        } else if case .group = action.kind {
            return
        } else if action == .hide {
            hideSelectedRow()
        } else if case .take(let spot, let name) = action.kind {
            let chip = target.chip.map { _ in target.entry.id }
            guard let value = target.thing,
                  let offer = entry(spot)?.spot.thingActions.first(where: { $0.name == name && $0.fits(value) }) else { return }
            give(value, to: spot, by: offer, while: { [weak self] in chip == nil || self?.attachments.selectedChip?.spot == chip }) { [weak self] failure in
                if let chip { self?.failAttachment(Failure(failure), of: chip) } else { self?.toast(.failure(failure)) }
            }
        } else if action.kind == .playback {
            isPeekPaused.toggle()
        } else if place.isDetached {
            let declared = (try? target.entry.spot.action(action.callName)).flatMap { $0.lacksInput ? $0.itemForm(title: action.title) : nil }
            let asks = declared != nil || action.confirm != nil
            if asks, place == .window {
                toast(.failure("\(action.title) asks with a form or a second press, which a window does not show yet."))
            } else if let declared, action.confirm == nil {
                showInPanel(declared, of: action, on: target)
            } else if asks {
                press(target.entry.id)
            } else if target.entry.spot.takesHandlers, let sheet = sheets[target.entry.id] {
                Task { [weak self] in
                    guard case .form(let form) = await sheet.answer(to: action, item: target.item), let self else { return }
                    if place == .window {
                        toast(.failure("\(action.title) asks with a form, which a window does not show yet."))
                    } else {
                        showInPanel(form, of: action, on: target)
                    }
                }
            } else {
                sheets[target.entry.id]?.run(action, item: target.item)
            }
        } else if action == .history {
            showTimeline(about: target.entry.id)
        } else if action == .open {
            presentSheet(of: target.entry.id)
        } else if let typed = try? target.entry.spot.action(action.callName), typed.lacksInput {
            show(.form(typed.itemForm(title: action.title)), of: action, on: target, prefill: "")
        } else if case .command(let command) = action.kind {
            hidePanel(after: action.after)
            sheets[target.entry.id]?.pressKey(command)
        } else if action.after == .stay {
            perform(action, on: target)
        } else if target.entry.spot.takesHandlers {
            perform(action, on: target, closes: true)
        } else if let item = target.item {
            pick(item, of: target.entry, action: action)
        } else {
            hidePanel(after: action.after)
            perform(action, on: target)
        }
    }

    func showInPanel(_ form: ItemForm, of action: CommandAction, on target: Target) {
        afterShowing({ showPanel() }) { [weak self] in self?.show(.form(form), of: action, on: target, prefill: "") }
    }

    func hidePanel(after: AfterPress) {
        if after == .close, isShown { host.dismiss() }
    }

    func perform(_ action: CommandAction, on target: Target, closes: Bool = false) {
        guard target.entry.spot.takesHandlers, let sheet = sheets[target.entry.id] else {
            sheets[target.entry.id]?.run(action, item: target.item)
            return
        }
        let wait = startWaiting(action.openWords)
        Task { [weak self] in
            let answer = await sheet.answer(to: action, item: target.item, closes: closes)
            self?.endWaiting(wait)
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
            if opensSheet { pushFirst(id, moving: isShown) }
            self.form = FormSession(draft: FormDraft(form: form, prefill: prefill), entry: target.entry, action: action, item: target.item, openedSheet: opensSheet, tookSearch: !prefill.isEmpty)
        case .shown where target.entry.spot.kind.opensSheet:
            if openSheetID != id { pushFirst(id, moving: isShown) }
        case .shown, .done:
            hidePanel(after: action.after)
        case .moved, .stopped:
            break
        }
    }

    public func changeSetting(_ key: String, of id: String) -> Bool {
        guard let entry = entry(id), let sheet = sheets[id] else { return false }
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
        ask(action, on: Target(entry: entry, item: nil), whileShown: true) { try await sheet.change(action) }
        return true
    }

    public func chooseFormOption(_ item: SpotItem) {
        asOnePress {
            if form?.draft.picking != nil {
                takeFormPick(item.run)
            } else {
                form?.draft.choose(item.run)
                submitForm()
            }
        }
    }

    func takeFormPick(_ id: String? = nil) {
        guard var draft = form?.draft, let field = draft.pickedField else { return }
        if let id { draft.choose(id) }
        if let id = draft.choices?.selectedItem?.run, let act = draft.act(named: id) {
            draft.endPicking()
            if draft != form?.draft { form?.draft = draft }
            return runFormAct(act)
        }
        _ = draft.takePick()
        if draft != form?.draft { form?.draft = draft }
    }

    public func runFormAct(_ id: String, of name: String) {
        guard let act = form?.draft.form.fields.first(where: { $0.name == name })?.acts.first(where: { $0.id == id }) else { return }
        asOnePress {
            runFormAct(act)
        }
    }

    func runFormAct(_ act: CommandAction, option: String? = nil) {
        guard let form else { return }
        let wait = startWaiting(act.sendWords)
        let inputs = option.map { [TextBlock.Field(key: Self.optionInput, value: $0)] } ?? []
        Task {
            defer { endWaiting(wait) }
            do {
                guard case .form(let next)? = try await sheets[form.entry.id]?.submit(act, item: form.item, draft: form.draft, inputs: inputs),
                      self.form?.id == form.id else { return }
                let kept = FormDraft(form: next, after: self.form?.draft ?? form.draft)
                self.form?.draft = kept
            } catch {
                toast(.failure("\(act.title) failed. \(Self.reason(error))"))
            }
        }
    }

    public func setFormValue(_ text: String, for name: String) {
        asOnePress {
            form?.draft.set(text, for: name)
        }
    }

    public func focusFormField(_ name: String?) {
        guard let draft = form?.draft, draft.focusing(name) != draft.focus else { return }
        asOnePress {
            form?.draft.focus(on: name)
        }
    }

    public func cancelForm() {
        pendingAsk = nil
        guard let form else { return }
        self.form = nil
        if form.openedSheet {
            closeSheet(moving: true)
        } else if form.route != nil, !popPage() {
            closeSheet(moving: true)
        }
    }

    func showPageForm(_ form: ItemForm, of id: String) {
        guard openSheetID == id, let entry = entry(id), let route = sheets[id]?.route, self.form?.route != route else { return }
        let press = CommandAction(id: ScriptEntry.press.name, title: form.title)
        self.form = FormSession(draft: FormDraft(form: form), entry: entry, action: press, item: nil, openedSheet: false, route: route)
    }

    public func submitForm() {
        guard let form else { return }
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
        let wait = startWaiting(form.action.sendWords)
        Task {
            defer { endWaiting(wait) }
            do {
                switch try await sheets[form.entry.id]?.submit(form.action, item: form.item, draft: draft) {
                case .done? where self.form?.id == form.id:
                    self.form = nil
                    if form.tookSearch, openSheet?.query.isEmpty == false { openSheet?.search("") }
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

extension SpotsModel {
    static let waitPause: Duration = .milliseconds(300)
    static let optionInput = "option"

    func startWaiting(_ words: String) -> UUID {
        let id = UUID()
        waits[id] = words
        Task { [weak self] in
            try? await Task.sleep(for: Self.waitPause, tolerance: .milliseconds(50))
            guard let self, let words = self.waits[id] else { return }
            self.shownWait = id
            let hint = HintWords(words)
            if self.waitWords != hint { self.waitWords = hint }
        }
        return id
    }

    func endWaiting(_ id: UUID) {
        waits[id] = nil
        guard shownWait == id else { return }
        shownWait = nil
        if waitWords != nil { waitWords = nil }
    }
}
