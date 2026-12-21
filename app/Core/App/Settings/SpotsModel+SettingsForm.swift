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
            if row.isOfApp, let form = AppSetting(rawValue: row.key)?.form {
                listForm = ListForm(row: row, draft: FormDraft(form: form))
                return
            }
            guard let entry = entry(row.spot), let run = runsByID[row.spot], let new = settingsBook.settingItems[row.item]?.new else { return }
            openForm(of: entry, for: new) { [settingsBook] in
                let answer = try await run.change(action: new, item: nil)
                settingsBook.readSettingItems(of: row.spot)
                return answer
            }
        }
    }

    public func remove(_ item: SpotItem, from row: SettingRow) {
        asOnePress {
            if row.isOfApp {
                Task { [settingsBook] in await settingsBook.remove(item.run, from: row) }
                return
            }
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
                toast(.failure("\(action.title) failed. \(Self.reason(error))"))
            }
        }
    }

    private func show(_ form: ItemForm, of entry: Entry, for action: CommandAction, item: SpotItem?) {
        settingsForm = FormSession(draft: FormDraft(form: form), entry: entry, action: action, item: item, openedSheet: false)
    }

    public func setSettingsFormValue(_ text: String, for name: String) {
        listForm?.draft.set(text, for: name)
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
            if listForm != nil { listForm = nil }
        }
    }

    public func submitSettingsForm() {
        asOnePress {
            if let list = listForm { return keep(list) }
            guard let form = settingsForm else { return }
            if let missing = form.draft.missing { return toast(.failure("Enter a value for \(missing.label).")) }
            send(form, keeping: false)
        }
    }

    private func keep(_ list: ListForm) {
        if let missing = list.draft.missing { return toast(.failure("Enter a value for \(missing.label).")) }
        listForm = nil
        Task { [settingsBook] in await settingsBook.add(list.item, to: list.row) }
    }

    private func send(_ form: FormSession?, keeping: Bool) {
        guard let form, let run = runsByID[form.entry.id] else { return }
        Task {
            do {
                let answer = try await settingsBook.change(actionsOf: form.entry.id, named: Self.change(of: form.item, by: form.action)) {
                    try await run.submit(form.action, item: form.item, draft: form.draft)
                }
                settingsBook.readSettingItems(of: form.entry.id)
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
