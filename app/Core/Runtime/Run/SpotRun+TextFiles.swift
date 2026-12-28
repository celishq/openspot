import Foundation

extension SpotRun {
    func followTextFiles() {
        guard let parts = showsSheet ? panel?.parts : [] else { return }
        textFiles.follow(parts) { part, path in
            let place = place(ofFileAt: path)
            return TextFile(place, clock: runs.clock) { [weak self] event in self?.take(event, of: part.id, in: place, action: part.act?.word) }
        }
    }

    private func place(ofFileAt path: String) -> TextFilePlace {
        let fence = spot.fence(in: runs.settings).map { SpotFence($0, of: spot, in: runs.environment) }
        let url = URL(fileURLWithPath: path).standardizedFileURL
        let data = ScriptProcess.dataFolder(base: runs.environment, dataName: spot.dataName)
        return TextFilePlace(url: url, conflictsFolder: data.appendingPathComponent("conflicts", isDirectory: true)) {
            let real = URL(fileURLWithPath: Sandbox.real(url.path))
            guard let fence else { return real.path }
            return fence.allows(reading: real) && fence.allows(writing: real) ? real.path : nil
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
        case .conflict(let copy): onReport(.toast(ToastNote(words: "\(place.name) also changed elsewhere. That version is kept as \(copy.lastPathComponent).", kind: .failure, fix: .url(copy))))
        case .failed(let words): onReport(.toast(.failure(words)))
        }
    }
}
