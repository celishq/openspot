import Foundation

extension SettingsBook {
    public func edit(look name: String) async {
        guard let look = looks.first(where: { $0.name == name }), !look.isBuiltIn else { return }
        if !look.isUsed { await run(ThemeCall.use(name), as: "theme use") }
        guard let used = looks.first(where: { $0.name == name && $0.isUsed }), let stash = stash(of: name) else { return }
        let pending = await Task.detached { try? stash.keep() }.value
        if look.isEdited { await run(ThemeCall.reload, as: "theme reload") }
        var edit = LookEdit(name: name, theme: (looks.first { $0.name == name } ?? used).theme)
        if let pending { edit.resume(pending) }
        start(edit)
        await keepLook()
        _ = await Task.detached { try? stash.drop() }.value
    }

    public var lookInUse: ListedTheme? {
        looks.first(where: \.isUsed)
    }

    public func makeLook(from name: String? = nil) async {
        let before = looks.first(where: \.isUsed)?.name
        let names = looks.map(\.name)
        if let name {
            await run(ThemeCall.duplicate(name), as: "theme duplicate")
        } else {
            await makeDraft()
        }
        guard let made = looks.first(where: { !names.contains($0.name) }) else { return }
        if let stash = stash(of: made.name) { _ = await Task.detached { try? stash.keep() }.value }
        start(LookEdit(name: made.name, theme: made.theme, isMade: true, before: before))
    }

    private var themes: ThemeFolder? {
        model?.runs.api.map { ThemeFolder(config: $0.places.config, builtIn: $0.mac.theme) }
    }

    private func stash(of name: String) -> LookStash? {
        themes?.stash(of: name)
    }

    private func makeDraft() async {
        guard let themes else { return }
        let made = await Task.detached { Result { try themes.make(named: LookEdit.newName, isDraft: true) } }.value
        if case .failure(let error) = made { model?.toast(.failure((error as? SpotError)?.reason ?? String(describing: error))) }
        await run(ThemeCall.reload, as: "theme reload")
    }

    private func markDraft(_ name: String, _ isDraft: Bool) async {
        guard let themes else { return }
        await Task.detached { try? themes.mark(name, isDraft: isDraft) }.value
        await read()
    }

    public func changeLook(_ change: (inout LookEdit) -> Void) {
        guard var edit = lookEdit else { return }
        change(&edit)
        guard edit != lookEdit else { return }
        lookEdit = edit
        model?.preview(edit.listed)
        keepLookSoon()
    }

    public func keepLook() async {
        lookWrite?.cancel()
        lookWrite = nil
        guard let edit = lookEdit, !edit.changed.isEmpty else { return }
        let written = edit.changed
        await run(ThemeCall.set(LookEdit.words(of: written)), as: "theme set")
        guard lookEdit?.name == edit.name else { return }
        lookEdit?.keep(written)
    }

    private func keepLookSoon() {
        lookWrite?.cancel()
        lookWrite = Task { [weak self] in
            try? await Task.sleep(for: Self.lookPause, tolerance: Self.lookPause / 4)
            guard !Task.isCancelled else { return }
            await self?.keepLook()
        }
    }

    private static let lookPause = Duration.milliseconds(500)

    public func leaveLook(isTouched: Bool = false) async {
        await keepLook()
        guard let edit = end() else { return }
        if let stash = stash(of: edit.name) { _ = await Task.detached { try? stash.drop() }.value }
        let title = edit.title.trimmingCharacters(in: .whitespacesAndNewlines)
        let name = !title.isEmpty && title != edit.name ? title : edit.name
        if name != edit.name { await run(ThemeCall.rename(edit.name, name), as: "theme rename") }
        let isTouched = isTouched || edit.hasChanges
        if isTouched, looks.first(where: { $0.name == name })?.isDraft == true { await markDraft(name, false) }
        if !isTouched, edit.isMade, let before = edit.before, before != edit.name { await run(ThemeCall.use(before), as: "theme use") }
    }

    public func trashLook() async {
        guard let edit = end() else { return }
        await delete(theme: edit.name)
        if let before = edit.before, before != edit.name { await run(ThemeCall.use(before), as: "theme use") }
    }

    public func duplicateLook() async {
        guard let edit = lookEdit else { return }
        await leaveLook(isTouched: true)
        let title = edit.title.trimmingCharacters(in: .whitespacesAndNewlines)
        let name = looks.contains { $0.name == title } ? title : edit.name
        let names = looks.map(\.name)
        await run(ThemeCall.duplicate(name), as: "theme duplicate")
        guard let made = looks.first(where: { !names.contains($0.name) && $0.isUsed }) else { return }
        start(LookEdit(name: made.name, theme: made.theme, before: edit.before))
    }

    public func copyLook(_ name: String) async {
        await run(ThemeCall.copy(name), as: "theme duplicate")
    }

    private func start(_ edit: LookEdit) {
        lookEdit = edit
        model?.preview(edit.listed)
    }

    private func end() -> LookEdit? {
        guard let edit = lookEdit else { return nil }
        lookWrite?.cancel()
        lookWrite = nil
        lookEdit = nil
        model?.preview(nil)
        return edit
    }
}
