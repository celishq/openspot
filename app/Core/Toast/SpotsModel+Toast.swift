import Foundation

extension SpotsModel {
    public func toast(_ note: ToastNote, of spot: String = "") {
        toasts.add(note, spot: spot, press: press(fixing: note, of: spot), fixKey: note.fix == nil ? nil : config.fixKey)
        host.toast(note, of: spot)
    }

    private func press(fixing note: ToastNote, of spot: String) -> @MainActor @Sendable () -> Void {
        switch note.fix {
        case .url(let url): { [weak self] in self?.openFix(url) }
        case .schedule(let id): { [weak self] in self?.runs.allowSchedule(of: id) }
        case .settings: { [weak self] in self?.openSettings(at: .general) }
        case nil: { [weak self] in self?.press(note, of: spot) }
        }
    }

    func openFix(_ url: URL) {
        if let access = MacAccess(pane: url), openSettings(at: .accessOf(access)) { return }
        host.open(url)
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
