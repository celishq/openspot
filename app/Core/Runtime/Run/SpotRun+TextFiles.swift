import Foundation

extension SpotRun {
    func keepTextFiles() {
        guard showsSheet, let parts = panel?.parts else { return }
        let paths = Dictionary(parts.compactMap { part in part.filePath.map { (part.id, $0) } }) { first, _ in first }
        guard !paths.isEmpty || !textFiles.isEmpty else { return }
        for (id, file) in textFiles where paths[id] != file.place.url.path { leave(file, of: id) }
        for (id, path) in paths {
            if let file = textFiles[id] { file.look() } else { textFiles[id] = textFile(id, at: path) }
        }
    }

    func leaveTextFiles() {
        guard !showsSheet else { return }
        for (id, file) in textFiles { leave(file, of: id) }
    }

    private func leave(_ file: TextFile, of id: String) {
        textFiles[id] = nil
        Task { await file.leave() }
    }

    private func textFile(_ id: String, at path: String) -> TextFile {
        let action = panel?.parts.first { $0.id == id }?.act?.word
        let place = place(ofFileAt: path)
        return TextFile(place, clock: runs.clock) { [weak self] event in self?.take(event, of: id, in: place, action: action) }
    }

    private func place(ofFileAt path: String) -> TextFilePlace {
        let environment = runs.environment
        let data = ScriptProcess.dataFolder(base: environment, dataName: spot.dataName).standardizedFileURL
        let temp = ScriptProcess.tempFolder(base: environment, dataName: spot.dataName ?? spot.id).path
        let home = environment["HOME"] ?? NSHomeDirectory()
        let sandbox = spot.fence(in: runs.settings)
        let url = URL(fileURLWithPath: path).standardizedFileURL
        return TextFilePlace(url: url, copiesFolder: data.appendingPathComponent("copies", isDirectory: true)) {
            let real = URL(fileURLWithPath: Sandbox.real(url.path))
            guard let sandbox else { return real.path }
            let isAllowed = sandbox.allows(reading: real, data: data.path, temp: temp, home: home) && sandbox.allows(writing: real, data: data.path, temp: temp, home: home)
            return isAllowed ? real.path : nil
        }
    }

    private func take(_ event: TextFile.Event, of id: String, in place: TextFilePlace, action: String?) {
        switch event {
        case .saved:
            guard let action else { return }
            let value = TextBlock.Field(key: Self.valueInput, value: place.url.path)
            let inputs = panel?.inputs ?? [TextBlock.Field(key: id, value: place.url.path)]
            let key = Self.key(part: id)
            if let older = running(key) { stop(older) }
            act(Message(action, inputs: inputs + [value]), key: key, as: Act(generation: panel?.generation, keeping: id, showsAfter: showsSheet))
        case .changed: if showsSheet { show(need: .change) }
        case .conflict(let copy): onReport(.toast(ToastNote(words: "\(place.name) also changed elsewhere. That version is kept as \(copy).", kind: .failure)))
        case .failed(let words): onReport(.toast(.failure(words)))
        }
    }
}
