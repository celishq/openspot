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

    init(name: String, left: String, from now: Config, to next: Config, secrets: Set<String>) {
        let off = { (config: Config) in Set(config.settings.filter { $0.key == ReservedSetting.enabled && $0.value == "false" }.map(\.spot)) }
        let values = { (config: Config) in Set(config.settings.filter { !ReservedSetting.isReserved($0.key) }) }
        let stopped = off(next).subtracting(off(now))
        self.init(name: name, left: left, stopped: stopped, changed: Set(values(now).symmetricDifference(values(next)).map(\.spot)).union(secrets))
    }

    func names(in running: [String: String], but caller: String?) -> [String] {
        running.filter { $0.key != caller && (stopped.contains($0.key) || changed.contains($0.key)) }.values.sorted()
    }
}
