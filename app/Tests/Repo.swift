import Foundation
@testable import OpenspotCore

enum Repo {
    static let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    static let spotFolders = ["core", "store", "examples", "admin"]
    static let theme = root.appendingPathComponent("app/Themes/openspot.theme/theme.toml")

    static func spot(_ name: String) -> URL {
        spotFolders.map { root.appendingPathComponent("\($0)/\(name).spot") }.first { FileManager.default.fileExists(atPath: $0.path) }
            ?? root.appendingPathComponent("\(name).spot")
    }

    static func scan(_ name: String) throws -> Spot? {
        try SpotsFolder(url: spot(name).deletingLastPathComponent(), core: root.appendingPathComponent("core")).scan().spots.first { $0.id == name }
    }
}
