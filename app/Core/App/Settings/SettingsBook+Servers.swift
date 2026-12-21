import Foundation

extension SettingsBook {
    static let reachLimit = 32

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
        for server in model.files.serverList(in: model.config).servers {
            guard let address = ServerAddress(server.address) else { continue }
            Task { [weak self] in
                let check = await ServerCheck.read(address, through: fetch)
                self?.keep(check, of: address.text)
            }
        }
    }

    func keep(_ check: ServerCheck, of address: String) {
        reachOrder.removeAll { $0 == address }
        reachOrder.append(address)
        while reachOrder.count > Self.reachLimit { reach[reachOrder.removeFirst()] = nil }
        if reach[address] != check { reach[address] = check }
    }
}
