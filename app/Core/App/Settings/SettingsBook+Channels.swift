import Foundation

extension SettingsBook {
    public var channels: [Channel] {
        model?.channels.all ?? []
    }

    public func isConnected(_ channel: Channel) -> Bool {
        model?.channels.connected.contains(channel.id) == true
    }

    public func takers(of channel: Channel) -> [Spot] {
        model?.spots(takingFrom: channel.id) ?? []
    }

    public func sendsOut(_ spot: String) -> Bool {
        spots.standing(spot).map { SpotReach(spot: $0.spot).sends != .nowhere } ?? false
    }

    public func mailAddress(of channel: Channel) -> String? {
        model?.channels.mailDoors[channel.server].map(channel.mailAddress)
    }

    public func readMailDoor(of channel: Channel) async {
        guard let model else { return }
        await model.channels.readMailDoor(of: channel.server, through: model.files.fetch)
    }

    public func addChannel(named name: String, to row: SettingRow? = nil) async {
        guard let model, !name.isEmpty else { return }
        await doing {
            let server = model.files.chosen(in: model.config).api
            let channel = try await model.channels.add(named: name, server: server)
            if let row { await add(channel.id, to: row) }
        }
    }

    public func change(_ channel: Channel, name: String? = nil, keep: Int? = nil) async {
        await doing { try model?.channels.change(channel.id, name: name, keep: keep) }
    }

    public func remove(_ channel: Channel) async {
        let rows = rows.all.filter { $0.kind == .channels && items(of: $0).contains(channel.id) }
        let befores = rows.map { ($0, items(of: $0)) }
        remember(named: "Remove \(channel.name)", from: { [weak self] in
            await self?.doing { try self?.model?.channels.bring(back: channel) }
            for (row, items) in befores { await self?.set(row, to: items.joined(separator: "\n")) }
        }) { book in
            { [weak book] in await book?.doing { try await book?.model?.remove(channel: channel.id) } }
        }
        await doing { try await model?.remove(channel: channel.id) }
        note = SettingsNote(words: "Removed \(channel.name)")
        await read()
    }

    public func replaceAddress(of channel: Channel) async -> Channel? {
        var new: Channel?
        await doing { new = try await model?.replace(channel: channel.id) }
        await read()
        return new
    }

    public func copy(_ text: String) async {
        await run(ClipboardCall.copy(.text(text)), as: "clipboard copy")
    }

    private func doing(_ work: () async throws -> Void) async {
        do { try await work() } catch { model?.toast(.failure((error as? SpotError)?.reason ?? error.localizedDescription)) }
    }
}
