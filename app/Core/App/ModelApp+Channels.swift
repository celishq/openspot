import Foundation

extension ModelApp {
    public func channels() async -> [Channel] {
        await model.channels.all
    }

    public func addChannel(named name: String, server: String, keep: Int, for spot: Spot?) async throws -> String {
        guard (Channel.shortestKeep...Channel.longestKeep).contains(keep) else { throw SpotError.failed(1, "A channel keeps a message for 1 minute to 7 days, such as --keep 10m.") }
        return try await model.addChannel(named: name, server: server, keep: keep, for: spot).block
    }

    public func removeChannel(_ id: String) async throws {
        guard await model.channels.all.contains(where: { $0.id == id }) else { throw SpotError.failed(1, "Openspot has no channel \(id). Run `openspot channel list` to see each one.") }
        try await model.remove(channel: id)
    }

    public func answer(message id: String, version: String?, with text: String, among channels: Set<String>?, isQuiet: Bool) async throws {
        try await model.channels.answer(id, version: version, with: text, among: channels, isQuiet: isQuiet)
    }
}
