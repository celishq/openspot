import Foundation

struct PushedRuns {
    struct Entry {
        let turn: Int
        let action: Manifest.Action
        let route: String?
        let asking: String
        fileprivate(set) var end: CheckedContinuation<RunEnd, Never>?
    }

    private var entries: [String: Entry] = [:]
    private var turns = 0

    subscript(id: String) -> Entry? {
        entries[id]
    }

    func isWaiting(for id: String) -> Bool {
        entries[id]?.end != nil
    }

    mutating func hold(_ id: String, action: Manifest.Action, route: String?, for asking: String) -> Int {
        end(id, .cancelled)
        turns += 1
        entries[id] = Entry(turn: turns, action: action, route: route, asking: asking)
        return turns
    }

    mutating func wait(for id: String, turn: Int, _ end: CheckedContinuation<RunEnd, Never>) {
        guard entries[id]?.turn == turn else { return end.resume(returning: .cancelled) }
        entries[id]?.end = end
    }

    mutating func answer(_ lines: Frame, from id: String) {
        guard isWaiting(for: id), let action = entries[id]?.action else { return }
        if let failure = lines.failure { return end(id, .failed(failure)) }
        if let fault = action.fault(in: lines.outputs) { return end(id, .failed(.fault(fault))) }
        end(id, .values(lines.outputs))
    }

    mutating func end(_ id: String, turn: Int, _ end: RunEnd) {
        guard entries[id]?.turn == turn else { return }
        self.end(id, end)
    }

    mutating func end(_ id: String, _ end: RunEnd) {
        entries.removeValue(forKey: id)?.end?.resume(returning: end)
    }

    mutating func endAll() {
        entries.keys.forEach { end($0, .cancelled) }
    }
}
