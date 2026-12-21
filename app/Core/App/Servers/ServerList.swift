import Foundation

public struct ServerList: Equatable, Sendable {
    public let servers: [ListedServer]
    public let chosen: ListedServer

    public init(servers: [ListedServer], chosen: ListedServer) {
        self.servers = servers
        self.chosen = servers.first { $0.address == chosen.address } ?? servers.first ?? chosen
    }

    public static func read(_ config: Config, builtIn: [ListedServer], build: OpenspotServers) -> ServerList {
        if !config.openspotServers.isEmpty {
            let chosen = config.openspotServers.first { $0.address == config.chosenServer } ?? config.openspotServers[0]
            return ServerList(servers: config.openspotServers, chosen: chosen)
        }
        var servers = builtIn
        var chosen = builtIn.first { $0.offer == ServerOffer(servers: build) } ?? builtIn[0]
        let given = Dictionary(uniqueKeysWithValues: OpenspotServer.allCases.compactMap { server in config.address(of: server).map { (server, $0) } })
        if !given.isEmpty {
            let filled = { (server: ListedServer) in OpenspotServers(store: server.offer.store ?? build.store, registry: server.offer.handles ?? build.registry, api: server.offer.api ?? build.api) }
            if let same = servers.first(where: { server in given.allSatisfy { $0.key.address(in: filled(server)) == $0.value } }) {
                chosen = same
            } else {
                let pick = { (server: OpenspotServer) in given[server] ?? server.address(in: filled(chosen)) }
                let offer = ServerOffer(relay: pick(.relay), blossom: pick(.blossom), handles: pick(.registry), api: pick(.api))
                let hosts = [given[.relay], given[.api], given[.blossom]].compactMap { $0.flatMap(URL.init(string:)) }.compactMap { url in url.host().map { host in url.port.map { "\(host):\($0)" } ?? host } }
                let address = given[.registry] ?? hosts.first ?? chosen.address
                chosen = ListedServer(address: address, offer: offer)
                servers = servers.filter { $0.address != address } + [chosen]
            }
        }
        for store in config.stores where !servers.contains(where: { $0.offer.store?.relay == store.relay }) {
            servers.append(ListedServer(address: URL(string: store.relay)?.host() ?? store.relay, offer: ServerOffer(relay: store.relay, blossom: store.blossom, handles: nil, api: nil)))
        }
        for domain in config.registries ?? [] where !servers.contains(where: { $0.offer.handles == domain || $0.address == domain }) {
            guard let handles = ServerAddress.domain(domain) else { continue }
            servers.append(ListedServer(address: handles, offer: ServerOffer(handles: handles)))
        }
        return ServerList(servers: servers, chosen: chosen)
    }

    public func servers(build: OpenspotServers, environment: [String: String]) -> OpenspotServers {
        let offered = OpenspotServers(store: chosen.offer.store ?? build.store, registry: chosen.offer.handles ?? build.registry, api: chosen.offer.api ?? build.api)
        let address = { (server: OpenspotServer) in server.given(in: environment) ?? server.address(in: offered) }
        return OpenspotServers(store: StoreAddress(relay: address(.relay), blossom: address(.blossom)), registry: address(.registry), api: address(.api))
    }

    func stores(build: OpenspotServers, environment: [String: String]) -> DefaultedList<StoreAddress> {
        DefaultedList(defaults: [servers(build: build, environment: environment).store], added: servers.compactMap(\.offer.store), key: \.relay)
    }

    func registries(build: OpenspotServers, environment: [String: String]) -> DefaultedList<String> {
        let chosen = servers(build: build, environment: environment).registry
        let defaults = chosen.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter(AccountHandle.isDomain)
        return DefaultedList(defaults: defaults, added: servers.compactMap(\.offer.handles).filter(AccountHandle.isDomain)) { $0 }
    }

    public func choosing(_ address: String) -> ServerList {
        ServerList(servers: servers, chosen: servers.first { $0.address == address } ?? chosen)
    }

    public func adding(_ server: ListedServer) -> ServerList {
        let kept = servers.contains { $0.address == server.address } ? servers.map { $0.address == server.address ? server : $0 } : servers + [server]
        return ServerList(servers: kept, chosen: chosen.address == server.address ? server : chosen)
    }

    public func removing(_ address: String) -> ServerList? {
        let kept = servers.filter { $0.address != address }
        guard let first = kept.first, kept.count < servers.count else { return nil }
        return ServerList(servers: kept, chosen: chosen.address == address ? first : chosen)
    }
}
