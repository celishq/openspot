extension SpotsModel {
    func turn(_ item: SpotItem, of run: SpotRun) -> Bool {
        guard run.list.takes(item) else { return false }
        run.list.turn(item)
        return true
    }

    func selectionRows(of run: SpotRun?) -> [KeyRow] {
        guard let run, run.list.picked != nil, run.selectedPart == nil else { return [] }
        let more = { (step: Int) -> @MainActor (ActionKey) -> Void in
            { key in run.list.addRows(by: step, toEdge: key.isCommand) }
        }
        return [
            KeyRow("a", command: true, does: { _ in run.list.pickAll() }),
            KeyRow("up", command: nil, shift: true, does: more(-1)),
            KeyRow("down", command: nil, shift: true, does: more(1)),
            KeyRow("escape") { _ in run.list.clearPicked() ? true : nil },
        ]
    }

    func selectHint(of target: Target) -> [HintWords.Group] {
        guard let run = runsByID[target.entry.id], run.list.picked != nil, run.selectedPart == nil else { return [] }
        return run.selectedItem.filter(run.list.takes).map { [HintWords.Group(key: "⏎", words: run.list.picked?.holds($0.run) == true ? "Deselect" : "Select")] } ?? []
    }
}

private extension Optional {
    func filter(_ isKept: (Wrapped) -> Bool) -> Wrapped? {
        flatMap { isKept($0) ? $0 : nil }
    }
}
