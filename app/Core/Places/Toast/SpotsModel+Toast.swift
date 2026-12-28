import Foundation

extension SpotsModel {
    public func toast(_ note: ToastNote, of spot: String = "", undo: (@MainActor @Sendable () -> Void)? = nil, lasts: TimeInterval = Toasts.duration, settle: (@MainActor () -> Void)? = nil) {
        toasts.add(
            note, spot: spot, mark: ToastMark(of: note, from: entry(spot)?.spot), press: undo ?? press(fixing: note, of: spot), fixKey: note.fix == nil ? nil : config.fixKey,
            lasts: note.lasts ?? lasts, chime: note.sound.flatMap { config.chime(for: $0, of: spot) }, settle: settle
        )
        host.toast(note, of: spot)
    }

    func wait(_ words: String, of spot: String, undo: (@MainActor @Sendable () -> Void)? = nil, _ work: @escaping @MainActor () -> Void) {
        toast(ToastNote(words: words, fix: .wait), of: spot, undo: undo, lasts: config.undoTime) { [weak self] in self?.asOnePress(work) }
    }

    private func press(fixing note: ToastNote, of spot: String) -> @MainActor @Sendable () -> Void {
        if let fix = note.fix { return { [weak self] in self?.run(fix) } }
        return { [weak self] in self?.press(note, of: spot) }
    }

    public func press(_ note: ToastNote, of spot: String) {
        guard !spot.isEmpty else { return }
        if let action = note.action {
            runs.byID[spot]?.trigger(Message(action, inputs: note.item.map { [TextBlock.Field(key: SpotRun.itemInput, value: $0)] } ?? []), key: ToastNote.key)
        } else {
            _ = open(spot)
        }
    }

    func askJoin(of one: Spot, and other: Spot) {
        toast(ToastNote(words: "Together, \(one.name) and \(other.name) can read your data and send it. Click to let them work together.", fix: .join(one.id, other.id)), of: one.id)
    }

    func askHeldRun(of id: String) {
        let name = runs.byID[id]?.spot.name ?? id
        let moment = runs.byID[id]?.spot.triggers.schedule.isEmpty == false ? "on a schedule" : "when the Mac sleeps or a display changes"
        toast(ToastNote(words: "\(name) runs by itself \(moment), so Openspot held its first run. Click to allow it.", fix: .schedule(id)), of: id)
    }
}
