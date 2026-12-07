import Foundation

extension SpotsModel {
    public func toast(_ note: ToastNote, of spot: String = "", undo: (@MainActor @Sendable () -> Void)? = nil, lasts: TimeInterval = Toasts.duration, settle: (@MainActor () -> Void)? = nil) {
        toasts.add(
            note, spot: spot, mark: ToastMark(of: note, from: entry(spot)?.spot), press: undo ?? press(fixing: note, of: spot), fixKey: note.fix == nil ? nil : config.fixKey,
            lasts: lasts, settle: settle
        )
        host.toast(note, of: spot)
    }

    func delay(_ words: String, of spot: String, undo: (@MainActor @Sendable () -> Void)? = nil, _ work: @escaping @MainActor () -> Void) {
        toast(ToastNote(words: words, fix: .undo), of: spot, undo: undo, lasts: config.undoTime) { [weak self] in self?.asOnePress(work) }
    }

    private func press(fixing note: ToastNote, of spot: String) -> @MainActor @Sendable () -> Void {
        if let fix = note.fix { return { [weak self] in self?.run(fix) } }
        return { [weak self] in self?.press(note, of: spot) }
    }

    public func press(_ note: ToastNote, of spot: String) {
        guard !spot.isEmpty else { return }
        if let action = note.action {
            runs.sheets[spot]?.trigger(Message(action), key: ToastNote.key)
        } else {
            _ = open(spot)
        }
    }

    func askSchedule(of id: String) {
        let name = runs.sheets[id]?.spot.name ?? id
        toast(ToastNote(words: "\(name) runs by itself on a schedule, so Openspot held its first run. Click to allow it.", fix: .schedule(id)), of: id)
    }
}
