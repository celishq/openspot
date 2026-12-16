import Foundation

extension SpotsModel {
    public func chooseSetting(_ key: String, of id: String) {
        guard let entry = entry(id), let run = runsByID[id] else { return }
        asOnePress {
            let action = CommandAction(id: key, title: "Change \(key)", scope: .spot, after: .stay)
            Task {
                do {
                    guard case .form(let form) = try await run.change(setting: key) else { return }
                    settingsForm = FormSession(draft: FormDraft(form: form), entry: entry, action: action, item: nil, openedSheet: false)
                } catch {
                    toast(.failure("\(action.title) failed. \(Self.reason(error))"))
                }
            }
        }
    }

    public func change(action row: SettingRow?, of id: String) {
        guard let entry = entry(id), let run = runsByID[id], let changer = entry.spot.changer else { return }
        asOnePress {
            let action = CommandAction.command(changer)
            let item = row.flatMap { row in row.action.map { SpotItem(title: row.title, run: $0) } }
            let open = { [self] (form: ItemForm) in
                settingsForm = FormSession(draft: FormDraft(form: form), entry: entry, action: action, item: item, openedSheet: false)
            }
            if changer.lacksInput { return open(changer.itemForm()) }
            Task {
                do {
                    try await settingsBook.change(actionsOf: id, named: row.map { "Change \($0.title)" } ?? action.title) {
                        if case .form(let form) = try await run.change(action: action, item: item) { open(form) }
                    }
                } catch {
                    toast(.failure("\(action.title) failed. \(Self.reason(error))"))
                }
            }
        }
    }

    public func setSettingsFormValue(_ text: String, for name: String) {
        settingsForm?.draft.set(text, for: name)
    }

    public func tapSettingsForm(_ id: String) {
        guard var draft = settingsForm?.draft else { return }
        asOnePress {
            let sends = draft.tap(id)
            settingsForm?.draft = draft
            if sends { send(settingsForm, keeping: draft.isMultiple) }
        }
    }

    public func cancelSettingsForm() {
        asOnePress {
            settingsForm = nil
        }
    }

    public func submitSettingsForm() {
        guard let form = settingsForm else { return }
        asOnePress {
            if let missing = form.draft.missing { return toast(.failure("Enter a value for \(missing.label).")) }
            send(form, keeping: false)
        }
    }

    private func send(_ form: FormSession?, keeping: Bool) {
        guard let form else { return }
        Task {
            do {
                let answer = try await runsByID[form.entry.id]?.submit(form.action, item: form.item, draft: form.draft)
                guard settingsForm?.id == form.id else { return }
                if case .form(let next)? = answer {
                    settingsForm?.draft = FormDraft(form: next, after: form.draft)
                } else if !keeping {
                    settingsForm = nil
                }
            } catch {
                toast(.failure("\(form.action.title) failed. \(Self.reason(error))"))
            }
        }
    }
}
