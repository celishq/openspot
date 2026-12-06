import Foundation
@testable import OpenspotCore

extension AppPlaces {
    static func test(_ environment: [String: String] = [:], trash: @escaping @Sendable (URL) throws -> Void = AppPlaces.systemTrash) -> AppPlaces {
        let name = "openspot-test-\(UUID().uuidString)"
        let home = FileManager.default.temporaryDirectory.appendingPathComponent(name, isDirectory: true)
        let own = ["OPENSPOT_CONFIG": home.appendingPathComponent("config", isDirectory: true).path].merging(environment) { _, given in given }
        return AppPlaces(environment: own, home: home, defaults: UserDefaults(suiteName: name) ?? .standard, trash: trash, defaultConfig: nil)
    }
}

extension CommandRequest {
    static func test(_ arguments: [String] = [], in environment: [String: String] = [:]) -> CommandRequest {
        CommandRequest(arguments: arguments, folder: environment["PWD"] ?? FileManager.default.temporaryDirectory.path)
    }
}
