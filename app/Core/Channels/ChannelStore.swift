import Foundation

public struct ChannelStore: Sendable {
    private enum Field {
        static let name = "name", key = "key", server = "server", keep = "keep"
    }

    private let secrets: SecretStore

    init(own: URL?) {
        secrets = SecretStore(file: own?.appendingPathComponent("channels.json"), account: "channels")
    }

    func read() throws -> [Channel] {
        try secrets.read().values.compactMap(Self.channel).sorted { ($0.name.lowercased(), $0.id) < ($1.name.lowercased(), $1.id) }
    }

    func keep(_ channel: Channel) throws {
        try secrets.change { $0[channel.id] = [Field.name: channel.name, Field.key: channel.key.nsec, Field.server: channel.server, Field.keep: String(channel.keep)] }
    }

    func remove(_ id: String) throws {
        try secrets.change { $0[id] = nil }
    }

    private static func channel(_ fields: [String: String]) -> Channel? {
        guard let name = fields[Field.name], let server = fields[Field.server], let key = fields[Field.key].flatMap({ try? AccountKey(nsec: $0) }) else { return nil }
        return Channel(key: key, name: name, server: server, keep: fields[Field.keep].flatMap(Int.init) ?? Channel.usualKeep)
    }
}
