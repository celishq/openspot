import Foundation

extension SpotsModel {
    private func file(of entry: Entry) -> URL {
        entry.spot.fault?.file ?? entry.spot.url
    }

    public func canRemove(_ id: String) -> Bool {
        cards.first { $0.id == id && $0.item == nil }.map { !folder.isCore($0.spot) && !$0.spot.isBuiltIn } ?? false
    }

    public func act(_ act: CardAct, on id: String) -> Bool {
        guard let entry = cards.first(where: { $0.id == id && $0.item == nil }) else { return false }
        asOnePress {
            switch act {
            case .edit where folder.isCore(entry.spot), .prompt where folder.isCore(entry.spot):
                toast(.failure("\(entry.state.title) comes with Openspot, so it cannot be edited. Make a spot of your own with New spot."))
            case .edit:
                if openEdit(of: entry) {
                    if !isShown { showWindow() }
                } else {
                    hidePanel()
                    edit(entry)
                }
            case .prompt: copyPrompt(changing: entry)
            case .share: share(entry)
            case .delete: remove(entry)
            case .stop: runs.stopJob(of: entry.id)
            case .float where !openInFloat(entry.id): toast(.failure("\(entry.state.title) has no sheet, so it can't open in a float."))
            case .float: break
            }
        }
        return true
    }

    func edit(_ entry: Entry) {
        let path = file(of: entry).path
        Task {
            do {
                _ = try await ScriptProcess.output(url: URL(fileURLWithPath: "/usr/bin/env"), arguments: ["open", "-t", path], base: runs.environment)
            } catch {
                toast(.failure("Openspot cannot open \(path). \(SpotError.reason(of: error))"))
            }
        }
    }

    func copyPrompt(changing entry: Entry) {
        let prompt = SpotPrompt(places: files)
        let file = file(of: entry)
        Task {
            let text = await prompt.readChange(of: file, id: entry.id, wish: nil, failure: entry.failure, faults: entry.spot.fault?.faults ?? [], runs: runs, stats: files.stats)
            do {
                toast(ToastNote(words: try await prompt.copy(text, base: runs.environment)))
            } catch {
                toast(.failure("The prompt for \(entry.spot.name) was not copied. \(SpotError.reason(of: error))"))
            }
        }
    }

    func remove(_ entry: Entry) {
        closeSheet(moving: isShown)
        let command = entry.spot.fault.map { Spot(id: entry.id, name: $0.name, url: $0.file) } ?? entry.spot
        let folder = folder
        let ids = Set(entries.filter { $0.spot.url == entry.spot.url }.map(\.spot.id) + [entry.id])
        let trash = files.trash
        let log = files.log
        let secrets = files.secrets
        let lock = files.lock
        let setups = SetupFolder(places: files)
        let url = entry.spot.url
        trashing.insert(url)
        rebuildEntries()
        let undo: @MainActor @Sendable () -> Void = { [weak self] in
            self?.trashing.remove(url)
            self?.rebuildEntries()
        }
        wait("Moved \(command.name) to the Trash.", of: "", undo: undo) { [weak self] in
            Task { [weak self] in
                let failure = await Self.discard(command, in: folder, trash: trash, log: log, secrets: secrets, lock: lock, setups: setups, of: ids)
                guard let self else { return }
                await reload()
                trashing.remove(url)
                if let failure {
                    rebuildEntries()
                    toast(.failure("\(command.name) was not removed. \(failure)"))
                }
            }
        }
    }

    @concurrent
    private nonisolated static func discard(
        _ spot: Spot, in folder: SpotsFolder, trash: @Sendable (URL) throws -> Void, log: CallLog, secrets: SecretStore, lock: SpotLock, setups: SetupFolder, of ids: Set<String>
    ) async -> String? {
        do {
            try folder.remove(spot, discard: trash)
            try lock.drop(SpotID(file: spot.url, manifest: Manifest(beside: spot.url)).description)
            log.remove(spot.id)
            try secrets.remove { ids.contains($0) }
            try setups.forget { ids.contains($0) }
            return nil
        } catch {
            return SpotError.reason(of: error)
        }
    }
}
