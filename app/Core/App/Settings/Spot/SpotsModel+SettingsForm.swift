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

    public func addItem(to row: SettingRow) {
        asOnePress {
            guard let entry = entry(row.spot), let run = runsByID[row.spot], let new = settingsBook.settingItems[row.item]?.new else { return }
            openForm(of: entry, for: new) { [settingsBook] in
                let answer = try await run.change(action: new, item: nil)
                settingsBook.readSettingItems(of: row.spot)
                return answer
            }
        }
    }

    func openNewItem(of row: SettingRow) {
        Task {
            await settingsBook.readItems(of: row.key, in: row.spot)
            guard settingsBook.isOpen else { return }
            addItem(to: row)
        }
    }

    public func remove(_ item: SpotItem, from row: SettingRow) {
        asOnePress {
            guard let run = runsByID[row.spot], let remove = settingsBook.settingItems[row.item]?.remove else { return }
            let words = remove.confirm ?? run.spot.commands.first { $0.id == remove.callName }?.confirm ?? "Removing \(item.title)."
            wait(words, of: row.spot) { [settingsBook] in run.run(remove, item: item) { settingsBook.readSettingItems(of: row.spot) } }
        }
    }

    public func flip(_ item: SpotItem, of row: SettingRow) {
        guard let run = runsByID[row.spot] else { return }
        asOnePress {
            run.pick(item) { [settingsBook] _ in settingsBook.readSettingItems(of: row.spot) }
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
                toast(.failure("\(action.title) failed. \(SpotError.reason(of: error))"))
            }
        }
    }

    private func show(_ form: ItemForm, of entry: Entry, for action: CommandAction, item: SpotItem?) {
        formPane.settings = FormSession(draft: FormDraft(form: form), entry: entry, action: action, item: item, openedSheet: false)
    }

    public func setSettingsFormValue(_ text: String, for name: String) {
        formPane.settings?.draft.set(text, for: name)
    }

    public func tapSettingsForm(_ id: String) {
        guard var draft = formPane.settings?.draft else { return }
        asOnePress {
            let sends = draft.tap(id)
            formPane.settings?.draft = draft
            if sends { send(formPane.settings, keeping: draft.isMultiple) }
        }
    }

    public func cancelSettingsForm() {
        asOnePress {
            formPane.settings = nil
        }
    }

    public func submitSettingsForm() {
        asOnePress {
            guard let form = formPane.settings else { return }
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
                settingsBook.readSettingItems(of: form.entry.id)
                guard formPane.settings?.id == form.id else { return }
                if case .form(let next) = answer {
                    formPane.settings?.draft = FormDraft(form: next, after: form.draft)
                } else if !keeping {
                    formPane.settings = nil
                }
            } catch {
                toast(.failure("\(form.action.title) failed. \(SpotError.reason(of: error))"))
            }
        }
    }
}
