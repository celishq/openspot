import Foundation

extension SpotRuns {
    func fill(_ name: String, of id: String) {
        guard let run = byID[id] else { return }
        let handler = Manifest.Triggers.cache + "." + name
        let key = "\(Manifest.Triggers.table).\(handler)"
        guard run.running(key) == nil else { return }
        run.trigger(Message(handler), key: key)
    }

    func cacheChanged(_ id: String) {
        guard let run = byID[id] else { return }
        if !run.answerQuery.isEmpty { run.askAnswer() }
        if run.isInView || isPanelOpen && isOnPanel(id) || desktopInSight.contains(id) { run.show(need: .change) } else { run.expireAnswer() }
        onReport(id, .cacheChange)
    }
}
