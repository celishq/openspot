import Foundation
@testable import OpenspotCore

extension AppPlaces {
    static func test(_ environment: [String: String] = [:], trash: @escaping @Sendable (URL) throws -> Void = AppPlaces.systemTrash) -> AppPlaces {
        let name = "openspot-test-\(UUID().uuidString)"
        let home = FileManager.default.temporaryDirectory.appendingPathComponent(name, isDirectory: true)
        let own = ["OPENSPOT_CONFIG": home.appendingPathComponent("config", isDirectory: true).path].merging(environment) { _, given in given }
        return AppPlaces(environment: own, home: home, defaults: UserDefaults(suiteName: name) ?? .standard, trash: trash, defaultConfig: nil, servers: .test)
    }

    static func test(in root: URL, fetch: Fetch = Fetch(), network: StoreNetwork? = .test()) -> AppPlaces {
        let trash = root.appendingPathComponent("trash", isDirectory: true)
        return AppPlaces(
            environment: [
                "OPENSPOT_CONFIG": root.appendingPathComponent("config").path, "OPENSPOT_SPOTS": root.appendingPathComponent("spots", isDirectory: true).path,
                "OPENSPOT_CORE": root.appendingPathComponent("core", isDirectory: true).path
            ],
            home: root,
            defaults: UserDefaults(suiteName: "openspot-test-\(UUID().uuidString)") ?? .standard,
            trash: { url in try FileManager.default.moveItem(at: url, to: trash.appendingPathComponent(UUID().uuidString + "-" + url.lastPathComponent)) },
            defaultConfig: nil,
            fetch: fetch,
            network: network,
            servers: .test
        )
    }
}

extension OpenspotServers {
    static let test = OpenspotServers(store: OpenspotServers.of().store, registry: "", api: OpenspotServers.of().api)
}

extension CommandRequest {
    static func test(_ arguments: [String] = [], in environment: [String: String] = [:]) -> CommandRequest {
        CommandRequest(arguments: arguments, folder: environment["PWD"] ?? FileManager.default.temporaryDirectory.path)
    }
}
