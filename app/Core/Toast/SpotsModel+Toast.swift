import Foundation

extension SpotsModel {
    public func toast(_ note: ToastNote, of spot: String = "") {
        toasts.add(note, spot: spot, icon: icon(of: note, from: spot), press: press(fixing: note, of: spot), fixKey: note.fix == nil ? nil : config.fixKey)
        host.toast(note, of: spot)
    }

    private func icon(of note: ToastNote, from id: String) -> Icon? {
        guard let spot = entry(id)?.spot else { return note.icon }
        if let icon = note.icon { return SpotFile.placed(icon, beside: spot.url) }
        return note.kind == .confirm ? spot.icon ?? .symbol(spot.symbol) : nil
    }

    private func press(fixing note: ToastNote, of spot: String) -> @MainActor @Sendable () -> Void {
        if let fix = note.fix { return { [weak self] in self?.run(fix) } }
        return { [weak self] in self?.press(note, of: spot) }
    }

    public func press(_ note: ToastNote, of spot: String) {
        guard !spot.isEmpty else { return }
        if let action = note.action {
            runs.sheets[spot]?.trigger(Message(action), key: ToastNote.head)
        } else {
            _ = open(spot)
        }
    }

    func askSchedule(of id: String) {
        let name = runs.sheets[id]?.spot.name ?? id
        toast(ToastNote(words: "\(name) runs by itself on a schedule, so Openspot held its first run. Click to allow it.", fix: .schedule(id)), of: id)
    }
}
