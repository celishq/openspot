import Foundation

extension SpotsModel {
    public func chooseFormFiles(for name: String) {
        guard let form, let field = form.draft.form.fields.first(where: { $0.name == name && $0.type == .file }) else { return }
        asOnePress {
            focusFormField(name)
            host.chooseFormFiles(folders: form.entry.spot.remoteSpot == nil, many: field.isMany) { [weak self] in self?.addFormFiles($0, to: name) }
        }
    }

    public func takesFormFiles(_ paths: [String]) -> Bool {
        !paths.isEmpty && formPane.saving == nil && form?.draft.fileField != nil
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
            formPane.endSend(of: id)
            form?.draft.remove(file: id)
            resumeSave()
        }
    }

    public func resendFormFile(_ id: FormFile.ID) {
        guard let form, let (field, file) = form.draft.file(id), file.failure != nil else { return }
        asOnePress {
            Task {
                guard let again = await FormFile.read([file.path], sends: form.entry.spot.remoteSpot != nil).first else { return }
                guard self.form?.id == form.id, self.form?.draft.replace(file: id, with: again) == true else { return }
                send(again, as: field, of: form)
            }
        }
    }

    func addFormFiles(_ paths: [String], to name: String) {
        guard let form, !paths.isEmpty else { return }
        Task {
            let files = await FormFile.read(paths, sends: form.entry.spot.remoteSpot != nil)
            guard self.form?.id == form.id, formPane.saving == nil, var draft = self.form?.draft else { return }
            let (added, gone) = draft.add(files, to: name)
            gone.forEach { formPane.endSend(of: $0) }
            self.form?.draft = draft
            added.first { $0.failure != nil }.map(say)
            added.forEach { send($0, as: name, of: form) }
        }
    }

    private func send(_ file: FormFile, as field: String, of form: FormSession) {
        guard file.state == .coming, let upload = FileUpload(spot: form.entry.spot, action: form.draft.form.action ?? form.action.callName, input: field, account: runs.api?.account, servers: runs.fetch.choice) else { return }
        let type = host.mediaType(of: file.path)
        let (fetch, session, id) = (runs.fetch, runs.remoteSpotSession, file.id)
        formPane.send(id, Task { [weak self] in
            let state: FormFile.State
            do {
                state = .sent(try await upload.send(file.path, as: type, through: fetch, in: session) { share in
                    Task { @MainActor in self?.formPane.hear(share, of: id) }
                })
            } catch {
                state = .failed(SpotError.reason(of: error))
            }
            guard !Task.isCancelled, let self, self.form?.id == form.id else { return }
            formPane.endSend(of: id)
            self.form?.draft.note(state, of: id)
            self.form?.draft.file(id).map { say($0.file) }
            resumeSave()
        })
    }

    private func say(_ file: FormFile) {
        guard let failure = file.failure else { return }
        toast(.failure("\(file.name) wasn't sent. \(failure)"))
    }

    private func resumeSave() {
        guard formPane.waitsForFiles, let draft = form?.draft, draft.failedFile != nil || !draft.isSending else { return }
        formPane.waitsForFiles = false
        formPane.saving = nil
        if draft.failedFile == nil { submitForm() }
    }
}
