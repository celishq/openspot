import Foundation

public struct ServerList: Equatable, Sendable {
    public let servers: [ListedServer]
    public let chosen: ListedServer

    public init(servers: [ListedServer], chosen: ListedServer) {
        self.servers = servers
        self.chosen = servers.first { $0.address == chosen.address } ?? servers.first ?? chosen
    }

    public static func builtIn(
        devState: String? = Bundle.main.object(forInfoDictionaryKey: "OpenspotDevState") as? String,
        choice: String? = Bundle.main.object(forInfoDictionaryKey: "OpenspotServers") as? String
    ) -> ServerList {
        let isDebug = !(devState ?? "").isEmpty
        let isLocal = choice == "local" || choice != "production" && isDebug
        return ServerList(servers: [.production] + (isLocal || isDebug ? [.local] : []), chosen: isLocal ? .local : .production)
    }

    public static func read(_ config: Config, builtIn: ServerList) -> ServerList {
        if !config.openspotServers.isEmpty {
            let chosen = config.openspotServers.first { $0.address == config.chosenServer } ?? config.openspotServers[0]
            return ServerList(servers: config.openspotServers, chosen: chosen)
        }
        var servers = builtIn.servers
        var chosen = builtIn.chosen
        for store in [config.defaultStore].compactMap(\.self) + config.stores where !servers.contains(where: { $0.offer.store?.relay == store.relay }) {
            servers.append(ListedServer(address: URL(string: store.relay)?.host() ?? store.relay, offer: ServerOffer(relay: store.relay, blossom: store.blossom, handles: nil, api: nil)))
        }
        if let marked = config.defaultStore { chosen = servers.first { $0.offer.store?.relay == marked.relay } ?? chosen }
        for domain in config.registries ?? [] where !servers.contains(where: { $0.offer.handles == domain || $0.address == domain }) {
            guard let handles = ServerAddress.domain(domain) else { continue }
            servers.append(ListedServer(address: handles, offer: ServerOffer(handles: handles)))
        }
        return ServerList(servers: servers, chosen: chosen)
    }

    public func offer(build: ServerOffer, environment: [String: String]) -> ServerOffer {
        let offered = chosen.offer.filled(by: build)
        let address = { (part: OpenspotServer) in part.given(in: environment) ?? part.address(in: offered) }
        return ServerOffer(store: address(.relay).flatMap { relay in address(.blossom).map { StoreAddress(relay: relay, blossom: $0) } }, handles: address(.handles), api: address(.api))
    }

    func stores(build: ServerOffer, environment: [String: String]) -> DefaultedList<StoreAddress> {
        DefaultedList(defaults: [offer(build: build, environment: environment).store].compactMap(\.self), added: servers.compactMap(\.offer.store), key: \.relay)
    }

    func registries(build: ServerOffer, environment: [String: String]) -> DefaultedList<String> {
        let chosen = offer(build: build, environment: environment).handles ?? ""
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
