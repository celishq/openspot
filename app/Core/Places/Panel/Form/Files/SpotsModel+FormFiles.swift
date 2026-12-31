import Foundation

extension SpotsModel {
    public func chooseFormFiles(for name: String) {
        guard let form, let field = form.draft.form.fields.first(where: { $0.name == name && $0.type == .file }), let pick = field.pick else { return }
        asOnePress {
            focusFormField(name)
            host.chooseFiles(form.entry.spot.remoteSpot == nil ? pick : pick.withoutFolders) { [weak self] in self?.addFormFiles($0, to: name) }
        }
    }

    public func takesFormFiles(_ paths: [String]) -> Bool {
        !paths.isEmpty && takesFiles && form?.draft.fileField != nil
    }

    private var takesFiles: Bool {
        formPane.saving == nil || formPane.sends.holdsSave
    }

    public func dropFormFiles(_ paths: [String]) -> Bool {
        guard takesFormFiles(paths), let field = form?.draft.fileField else { return false }
        asOnePress {
            keepPanelAfterDrop()
            addFormFiles(paths, to: field.name)
        }
        return true
    }

    public func pasteFormFiles() -> Bool {
        let paths = host.pastedPaths
        guard form?.draft.focusedField?.type == .file, takesFormFiles(paths), let field = form?.draft.fileField else { return false }
        addFormFiles(paths, to: field.name)
        return true
    }

    public func removeFormFile(_ id: FormFile.ID) {
        asOnePress {
            formPane.sends.end(id)
            form?.draft.change { $0.remove(id) }
            resumeSave()
        }
    }

    public func resendFormFile(_ id: FormFile.ID) {
        guard let form, let (field, file) = form.draft.files.found(id), file.failure != nil else { return }
        asOnePress {
            Task {
                guard let again = await FormFile.read([file.path], sends: form.entry.spot.remoteSpot != nil).first else { return }
                guard self.form?.id == form.id, self.form?.draft.files.found(id) != nil else { return }
                self.form?.draft.change { $0.replace(id, with: again) }
                send(again, as: field, of: form)
            }
        }
    }

    func addFormFiles(_ paths: [String], to name: String) {
        guard let form, !paths.isEmpty else { return }
        Task {
            let files = await FormFile.read(paths, sends: form.entry.spot.remoteSpot != nil)
            guard self.form?.id == form.id, takesFiles, var draft = self.form?.draft, let field = draft.form.fields.first(where: { $0.name == name && $0.type == .file }) else { return }
            let (added, gone) = draft.change { $0.add(files, to: field) }
            gone.forEach(formPane.sends.end)
            self.form?.draft = draft
            added.first { $0.failure != nil }.map(say)
            added.forEach { send($0, as: name, of: form) }
            resumeSave()
        }
    }

    private func send(_ file: FormFile, as field: String, of form: FormSession) {
        guard file.state == .coming, let upload = FileUpload(spot: form.entry.spot, action: form.draft.form.action ?? form.action.callName, input: field, account: runs.api?.account, servers: runs.fetch.choice) else { return }
        let type = host.mediaType(of: file.path)
        let (fetch, session, id) = (runs.fetch, runs.remoteSpotSession, file.id)
        formPane.sends.start(id, Task { [weak self] in
            let state: FormFile.State
            do {
                state = .sent(try await upload.send(file.path, as: type, through: fetch, in: session) { share in
                    Task { @MainActor in self?.formPane.sends.hear(share, of: id) }
                })
            } catch {
                state = .failed(SpotError.reason(of: error))
            }
            guard !Task.isCancelled, let self, self.form?.id == form.id else { return }
            formPane.sends.end(id)
            self.form?.draft.change { $0.note(state, of: id) }
            self.form?.draft.files.found(id).map { say($0.file) }
            resumeSave()
        })
    }

    private func say(_ file: FormFile) {
        guard let failure = file.failure, !isShown else { return }
        toast(.failure("\(file.name) wasn't sent. \(failure)"))
    }

    func holdSave() {
        formPane.sends.holdsSave = true
        formPane.saving = "Sending files…"
    }

    private func resumeSave() {
        guard formPane.sends.holdsSave, let files = form?.draft.files, files.failed != nil || !files.isSending else { return }
        formPane.sends.holdsSave = false
        formPane.saving = nil
        submitForm()
    }
}
