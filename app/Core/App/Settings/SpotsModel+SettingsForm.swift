import Foundation

extension SpotsModel {
    public func chooseSetting(_ key: String, of id: String) {
        guard let entry = entry(id), let run = runsByID[id] else { return }
        asOnePress {
            let action = CommandAction(id: key, title: "Change \(key)", scope: .spot, after: .stay)
            openForm(of: entry, for: action) { try await run.change(setting: key) }
        }
    }

    public func change(action row: SettingRow?, of id: String) {
        guard let entry = entry(id), let run = runsByID[id], let changer = entry.spot.changer else { return }
        asOnePress {
            let action = CommandAction.command(changer)
            let item = row.flatMap { row in row.action.map { SpotItem(title: row.title, run: $0) } }
            if changer.lacksInput { return show(changer.itemForm(), of: entry, for: action, item: item) }
            openForm(of: entry, for: action, item: item) { [settingsBook] in
                try await settingsBook.change(actionsOf: id, named: Self.change(of: item, by: action)) { try await run.change(action: action, item: item) }
            }
        }
    }

    private static func change(of item: SpotItem?, by action: CommandAction) -> String {
        item.map { "Change \($0.title)" } ?? action.title
    }

    private func openForm(of entry: Entry, for action: CommandAction, item: SpotItem? = nil, _ ask: @escaping @MainActor () async throws -> CallAnswer) {
        Task {
            do {
                if case .form(let form) = try await ask() { show(form, of: entry, for: action, item: item) }
            } catch {
                toast(.failure("\(action.title) failed. \(Self.reason(error))"))
            }
        }
    }

    private func show(_ form: ItemForm, of entry: Entry, for action: CommandAction, item: SpotItem?) {
        settingsForm = FormSession(draft: FormDraft(form: form), entry: entry, action: action, item: item, openedSheet: false)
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
        guard let form, let run = runsByID[form.entry.id] else { return }
        Task {
            do {
                let answer = try await settingsBook.change(actionsOf: form.entry.id, named: Self.change(of: form.item, by: form.action)) {
                    try await run.submit(form.action, item: form.item, draft: form.draft)
                }
                guard settingsForm?.id == form.id else { return }
                if case .form(let next) = answer {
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
