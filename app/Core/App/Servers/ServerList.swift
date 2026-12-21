import Foundation

public struct ServerList: Equatable, Sendable {
    public let all: [ListedServer]
    public let chosen: ListedServer

    public init(servers: [ListedServer], chosen: ListedServer) {
        self.all = servers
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
        if let list = config.serverList { return list }
        var servers = builtIn.all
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
        let address = { (part: ServerPart) in part.given(in: environment) ?? part.address(in: offered) }
        return ServerOffer(store: address(.relay).flatMap { relay in address(.blossom).map { StoreAddress(relay: relay, blossom: $0) } }, handles: address(.handles), api: address(.api))
    }

    func stores(build: ServerOffer, environment: [String: String]) -> DefaultedList<StoreAddress> {
        DefaultedList(defaults: [offer(build: build, environment: environment).store].compactMap(\.self), added: all.compactMap(\.offer.store), key: \.relay)
    }

    func registries(build: ServerOffer, environment: [String: String]) -> DefaultedList<String> {
        let chosen = offer(build: build, environment: environment).handles ?? ""
        let defaults = chosen.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter(AccountHandle.isDomain)
        return DefaultedList(defaults: defaults, added: all.compactMap(\.offer.handles).filter(AccountHandle.isDomain)) { $0 }
    }

    public func choosing(_ address: String) -> ServerList {
        ServerList(servers: all, chosen: all.first { $0.address == address } ?? chosen)
    }

    public func adding(_ server: ListedServer) -> ServerList {
        let kept = all.contains { $0.address == server.address } ? all.map { $0.address == server.address ? server : $0 } : all + [server]
        return ServerList(servers: kept, chosen: chosen.address == server.address ? server : chosen)
    }

    public func removing(_ address: String) -> ServerList? {
        let kept = all.filter { $0.address != address }
        guard let first = kept.first, kept.count < all.count else { return nil }
        return ServerList(servers: kept, chosen: chosen.address == address ? first : chosen)
    }
}
