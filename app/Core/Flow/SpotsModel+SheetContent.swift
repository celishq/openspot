import Foundation

extension SpotsModel {
    public func sheetContent(of entry: Entry) -> SheetContent {
        let id = entry.id
        let form = self.form?.entry.id == id ? self.form?.draft : nil
        return SheetContent(
            panel: shownParts(of: id),
            list: runsByID[id]?.list ?? ItemList(),
            state: runsByID[id]?.sheetState ?? entry.shownState,
            top: runsByID[id]?.top ?? .plain,
            form: form,
            recording: recording,
            keys: keys,
            selection: { [weak self] in
                guard let run = self?.runsByID[id] else { return 0 }
                return run.panel?.selectedPart == nil ? run.selection : Int.max
            },
            selectedPart: { [weak self] in self?.runsByID[id]?.selectedPart?.id },
            nudge: { [weak self] in self?.runsByID[id]?.nudge ?? .rest },
            menuOpening: { [weak self] in self?.runsByID[id]?.menuOpening },
            act: { [weak self] in self?.act(of: $0) },
            create: { [weak self] in self?.createAction }
        )
    }
}
