import Foundation

public struct ChannelStore: Sendable {
    private enum Field {
        static let name = "name", key = "key", server = "server", keep = "keep", isRemoved = "removed"
    }

    private let secrets: SecretStore

    init(own: URL?) {
        secrets = SecretStore(file: own?.appendingPathComponent("channels.json"), account: "channels")
    }

    func read() throws -> [Channel] {
        try channels { $0[Field.isRemoved] == nil }.sorted { ($0.name.lowercased(), $0.id) < ($1.name.lowercased(), $1.id) }
    }

    func removed() throws -> [Channel] {
        try channels { $0[Field.isRemoved] != nil }
    }

    func markRemoved(_ id: String) throws {
        try secrets.change { $0[id]?[Field.isRemoved] = "true" }
    }

    func forget() throws {
        try secrets.forget()
    }

    func keep(_ channel: Channel) throws {
        try secrets.change { $0[channel.id] = [Field.name: channel.name, Field.key: channel.key.nsec, Field.server: channel.server, Field.keep: String(channel.keep)] }
    }

    func drop(_ id: String) throws {
        try secrets.change { $0[id] = nil }
    }

    private func channels(where fits: ([String: String]) -> Bool) throws -> [Channel] {
        try secrets.read().values.filter(fits).compactMap(Self.channel)
    }

    private static func channel(_ fields: [String: String]) -> Channel? {
        guard let name = fields[Field.name], let server = fields[Field.server], let key = fields[Field.key].flatMap({ try? AccountKey(nsec: $0) }) else { return nil }
        return Channel(key: key, name: name, server: server, keep: fields[Field.keep].flatMap(Int.init) ?? Channel.usualKeep)
    }
}
