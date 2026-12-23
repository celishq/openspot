import Foundation

extension SpotsModel {
    public func spots(takingFrom channel: String) -> [Spot] {
        runsByID.values.map(\.spot).filter { $0.channels(in: runs.settings).contains(channel) }.sorted { $0.name < $1.name }
    }

    func remove(channel id: String) async throws {
        try channels.remove(id)
        try await swap(channel: id, for: nil)
    }

    func replace(channel id: String) async throws -> Channel? {
        guard let old = channels.all.first(where: { $0.id == id }) else { return nil }
        let new = try await channels.add(named: old.name, server: old.server, keep: old.keep)
        try await swap(channel: id, for: new.id)
        try channels.remove(id)
        return new
    }

    func swap(channel id: String, for next: String?) async throws {
        let fields = lastScan.scripts.flatMap { spot in spot.settings.filter { $0.parameter.type == ValueType.channels }.map { (spot.id, $0.id) } }
        let file = files.config
        let kept = try await Task.detached {
            try file.change { config in
                for (spot, field) in fields {
                    let picked = (config.setting(field, of: spot) ?? "").split(separator: "\n").map(String.init)
                    guard picked.contains(id) else { continue }
                    let left = picked.compactMap { $0 == id ? next : $0 }
                    config.set(setting: field, of: spot, to: left.isEmpty ? nil : left.joined(separator: "\n"))
                }
            }
        }.value
        configChanged(.app, to: kept)
    }
}
