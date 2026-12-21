import Foundation

public struct RelayStore: Hashable, Sendable {
    static let keptName = "relay"

    public let relay: URL
    public let blossom: URL
    public let folder: URL

    public init(relay: URL, blossom: URL, keptIn stores: URL, isDefault: Bool = true) {
        self.relay = relay
        self.blossom = blossom
        let name = isDefault ? Self.keptName : Self.keptName + "-" + (relay.host() ?? "") + (relay.port.map { "-\($0)" } ?? "")
        folder = stores.appendingPathComponent(name, isDirectory: true)
    }

    public init?(address: StoreAddress, keptIn stores: URL, isDefault: Bool) {
        guard let relay = URL(string: address.relay), let blossom = URL(string: address.blossom) else { return nil }
        self.init(relay: relay, blossom: blossom, keptIn: stores, isDefault: isDefault)
    }

    public static func all(environment: [String: String], config: Config, servers: ServerList, keptIn stores: URL) -> [RelayStore] {
        let addresses = addresses(environment: environment, config: config, servers: servers)
        return [defaultStore(environment: environment, config: config, servers: servers, keptIn: stores)] + addresses.added.compactMap { RelayStore(address: $0, keptIn: stores, isDefault: false) }
    }

    public static func addresses(environment: [String: String], config: Config, servers: ServerList) -> DefaultedList<StoreAddress> {
        ServerList.read(config, builtIn: servers).stores(build: servers.chosen.offer, environment: environment)
    }

    public static func defaultStore(environment: [String: String], config: Config, servers: ServerList, keptIn stores: URL) -> RelayStore {
        let address = addresses(environment: environment, config: config, servers: servers).defaults.first
        return address.flatMap { RelayStore(address: $0, keptIn: stores, isDefault: true) } ?? RelayStore(address: ListedServer.production.offer.store!, keptIn: stores, isDefault: true)!
    }

    public var name: String {
        relay.host() ?? relay.absoluteString
    }

    var copy: RelayCopy {
        RelayCopy(relay: relay, blossom: blossom, folder: folder)
    }
}
