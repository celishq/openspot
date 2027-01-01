import Foundation

extension SpotsModel {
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
        formPane.pendingAsk = nil
        guard let form else { return }
        guard form.back == .page else { return leave(form) }
        guard !popPage() else { return }
        closeSheet(moving: isShown)
        self.form = nil
    }

    private func leave(_ form: FormSession, after: AfterPress = .stay) {
        if isShown, after == .close || panelOpener == .form(form.id) { return close(on: Press(after: .close), ending: .form) {} }
        if form.back == .sheet { closeSheet(moving: isShown) }
        self.form = nil
    }

    func showPageForm(_ form: ItemForm, of id: String) {
        let route = runsByID[id]?.route
        guard openSheetID == id || flow.current?.spot == id, let entry = entry(id), self.form == nil || self.form?.route != route else { return }
        let press = CommandAction(id: ScriptEntry.press.name, title: form.title)
        self.form = FormSession(draft: FormDraft(form: form), entry: entry, action: press, item: nil, back: route == nil ? .sheet : .page, page: FlowSheet(spot: id, route: route))
    }

    public func submitForm() {
        guard let form, formPane.saving == nil else { return }
        asOnePress {
            if let failed = form.draft.files.failed { return toast(.failure("\(failed.name) wasn't sent. Try again, or remove it.")) }
            if let missing = form.draft.missing { return toast(.failure(missing.type == .file ? "Choose a file for \(missing.label)." : "Enter a value for \(missing.label).")) }
            if form.draft.files.isSending { return holdSave() }
            send(form, form.draft)
        }
    }

    private func keepOption(_ key: String, _ form: FormSession, _ draft: FormDraft) {
        let spot = form.entry.id
        do {
            let next = try files.config.change { $0.set(setting: key, of: spot, to: draft.values[key]) }
            leave(form)
            configChanged(.value(spot: spot, caller: nil), to: next)
        } catch {
            toast(.failure("\(form.action.title) failed. \(SpotError.reason(of: error))"))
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
            leave(form)
            configChanged(.value(spot: spot, caller: nil), to: kept)
        }
    }

    @concurrent
    private nonisolated static func keep(_ value: String?, key: String, of spot: String, in secrets: SecretStore) async -> String? {
        do {
            try secrets.keep(value, key: key, of: spot)
            return nil
        } catch {
            return SpotError.reason(of: error)
        }
    }

    func send(_ form: FormSession, _ draft: FormDraft) {
        if case .secret(let key) = form.action.kind { return keepSecret(key, form, draft) }
        if case .option(let key) = form.action.kind { return keepOption(key, form, draft) }
        if draft.form.closes, form.action.next.isEmpty, let run = runsByID[form.entry.id] {
            return close(on: Press(after: .close), ending: .form) { run.submitClosing(form.action, item: form.item, draft: draft) }
        }
        formPane.saving = "\(draft.form.wait ?? form.action.wait ?? "Saving")…"
        Task {
            defer { if afterHide == nil { formPane.saving = nil } }
            do {
                switch try await runsByID[form.entry.id]?.submit(form.action, item: form.item, draft: draft) {
                case .done? where self.form?.id == form.id:
                    leave(form, after: form.action.next.isEmpty ? form.action.after : .stay)
                    startNext(after: form.action, on: Target(entry: form.entry, item: form.item))
                case .form(let next)? where self.form?.id == form.id:
                    let kept = FormDraft(form: next, after: self.form?.draft ?? draft)
                    self.form?.draft = kept
                default:
                    break
                }
            } catch {
                toast(.failure("\(form.action.title) failed. \(SpotError.reason(of: error))"))
            }
        }
    }
}
