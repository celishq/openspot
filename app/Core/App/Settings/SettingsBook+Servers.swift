import Foundation

extension SettingsBook {
    static let checkLimit = 32

    public func choose(server address: String) async {
        guard let servers, servers.chosen.address != address else { return }
        await run(SettingCall.servers(servers.choosing(address)), as: "setting set")
    }

    public func add(server: ListedServer) async {
        guard let servers else { return }
        await run(SettingCall.servers(servers.adding(server)), as: "setting set")
    }

    public func remove(server address: String) async {
        guard let next = servers?.removing(address) else { return }
        await run(SettingCall.servers(next), as: "setting set")
    }

    public func serverDraft() -> ServerDraft {
        let fetch = model?.files.fetch ?? Fetch()
        return ServerDraft { [weak self] address in
            let check = await ServerCheck.read(address, through: fetch)
            await self?.keep(check, of: address.text)
            return check
        }
    }

    func checkServers() {
        guard let model else { return }
        let fetch = model.files.fetch
        for server in servers?.all ?? [] {
            guard let address = ServerAddress(server.address) else { continue }
            Task { [weak self] in
                let check = await ServerCheck.read(address, through: fetch)
                self?.keep(check, of: address.text)
            }
        }
    }

    func keep(_ check: ServerCheck, of address: String) {
        checkOrder.removeAll { $0 == address }
        checkOrder.append(address)
        while checkOrder.count > Self.checkLimit { checks[checkOrder.removeFirst()] = nil }
        if checks[address] != check { checks[address] = check }
    }
}
