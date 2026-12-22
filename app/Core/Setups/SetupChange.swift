import Foundation

public struct SetupChange: Equatable, Sendable {
    public let name: String
    public let left: String
    public let stopped: Set<String>
    public let changed: Set<String>

    init(name: String, left: String, stopped: Set<String>, changed: Set<String>) {
        self.name = name
        self.left = left
        self.stopped = stopped
        self.changed = changed
    }

    init(name: String, left: String, from now: Setup, to next: Setup, secrets: Set<String>, spots: [Spot]) {
        let values = { (setup: Setup) in Set(setup.settings.filter { !ReservedSetting.isReserved($0.key) }) }
        let stopped = Set(spots.filter { now.isOn($0) && !next.isOn($0) }.map(\.id))
        self.init(name: name, left: left, stopped: stopped, changed: Set(values(now).symmetricDifference(values(next)).map(\.spot)).union(secrets))
    }

    func warning(of open: [String: OpenWork], but caller: String?) -> String? {
        let held = open.filter { $0.key != caller && (stopped.contains($0.key) || changed.contains($0.key)) }.values
        guard !held.isEmpty else { return nil }
        let names = { (waits: Bool) in held.filter { $0.waits == waits }.map(\.name).sorted() }
        let clause = { (names: [String], one: String, more: String) in
            names.isEmpty ? nil : "\(ListFormatter.localizedString(byJoining: names)) \(names.count == 1 ? one : more)"
        }
        let clauses = [clause(names(false), "is running", "are running"), clause(names(true), "waits for your answer", "wait for your answer")].compactMap(\.self)
        return "\(clauses.joined(separator: ", ")), and the switch stops \(held.count == 1 ? "it" : "them")."
    }
}
