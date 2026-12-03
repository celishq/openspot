import Foundation

public struct AppData: Sendable {
    let folders: [URL]
    nonisolated(unsafe) let defaults: UserDefaults
    let account: AccountStore
    let secrets: SecretStore
    let trash: @Sendable (URL) throws -> Void

    init(folders: [URL], defaults: UserDefaults, account: AccountStore, secrets: SecretStore, trash: @escaping @Sendable (URL) throws -> Void) {
        self.folders = folders
        self.defaults = defaults
        self.account = account
        self.secrets = secrets
        self.trash = trash
    }

    public init(places: AppPlaces, bundle: String? = Bundle.main.bundleIdentifier) {
        let caches = places.home.appendingPathComponent("Library/Caches", isDirectory: true)
        let found = [
            places.configFolder,
            AppCache.folder(environment: places.environment, home: places.home),
            SwiftProgram.folder(of: places.configFolder, in: caches.appendingPathComponent("dev.openspot/swift", isDirectory: true)),
            bundle.map { caches.appendingPathComponent($0, isDirectory: true) }
        ].compactMap { $0?.standardizedFileURL }
        let folders = found.enumerated().filter { index, folder in
            !found[..<index].contains { folder.path == $0.path || folder.path.hasPrefix($0.path + "/") }
        }.map(\.element)
        self.init(folders: folders, defaults: places.defaults, account: places.account, secrets: places.secrets, trash: places.trash)
    }

    public func forget() throws {
        for folder in folders where FileManager.default.fileExists(atPath: folder.path) { try trash(folder) }
        for key in defaults.dictionaryRepresentation().keys { defaults.removeObject(forKey: key) }
        try account.remove()
        try secrets.forget()
    }
}
