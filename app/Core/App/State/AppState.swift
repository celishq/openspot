import Foundation

public struct AppState: Sendable {
    static let leftOut: Set<String> = ["logs", "Clipboard"]

    let folder: URL
    let folders: [URL]
    nonisolated(unsafe) let defaults: UserDefaults
    let account: AccountStore
    let secrets: SecretStore
    let channels: ChannelStore
    let trash: @Sendable (URL) throws -> Void

    init(folder: URL, folders: [URL], defaults: UserDefaults, account: AccountStore, secrets: SecretStore, channels: ChannelStore, trash: @escaping @Sendable (URL) throws -> Void) {
        self.folder = folder
        self.folders = folders
        self.defaults = defaults
        self.account = account
        self.secrets = secrets
        self.channels = channels
        self.trash = trash
    }

    public init(places: AppPlaces, bundle: String? = Bundle.main.bundleIdentifier, app: URL = Bundle.main.bundleURL) {
        let caches = places.home.appendingPathComponent("Library/Caches", isDirectory: true)
        let found = [
            places.configFolder,
            AppCache.folder(environment: places.environment, home: places.home),
            bundle.map { caches.appendingPathComponent($0, isDirectory: true) }
        ].compactMap { $0?.standardizedFileURL }
        let kept = [places.home, app].map { $0.resolvingSymlinksInPath().pathComponents }
        let folders = found.enumerated().filter { index, folder in
            let parts = folder.resolvingSymlinksInPath().pathComponents
            return !kept.contains { $0.starts(with: parts) } && !found[..<index].contains { folder.pathComponents.starts(with: $0.pathComponents) }
        }.map(\.element)
        self.init(folder: places.configFolder, folders: folders, defaults: places.defaults, account: places.account, secrets: places.secrets, channels: places.channels, trash: places.trash)
    }

    public func forget() throws {
        for folder in folders where FileManager.default.fileExists(atPath: folder.path) { try trash(folder) }
        for key in defaults.dictionaryRepresentation().keys { defaults.removeObject(forKey: key) }
        try account.remove()
        try secrets.forget()
        try channels.forget()
    }

    public func backup(into target: URL, facts: BackupFacts) throws -> Backup {
        let backup = Backup(url: Backup.freeURL(in: target, made: facts.made))
        let files = FileManager.default
        try files.createDirectory(at: backup.url, withIntermediateDirectories: true)
        do {
            let inside = backup.url.resolvingSymlinksInPath().path
            for entry in try kept() where !inside.hasPrefix(entry.resolvingSymlinksInPath().path + "/") {
                try files.copyItem(at: entry, to: backup.url.appendingPathComponent(entry.lastPathComponent))
            }
            try backup.write(facts)
        } catch {
            try? files.removeItem(at: backup.url)
            throw error
        }
        return backup
    }

    public func restore(_ backup: Backup) throws {
        for entry in try kept() { try trash(entry) }
        let files = FileManager.default
        try files.createDirectory(at: folder, withIntermediateDirectories: true)
        for entry in try backup.entries() {
            try files.copyItem(at: entry, to: folder.appendingPathComponent(entry.lastPathComponent))
        }
    }

    func kept() throws -> [URL] {
        guard FileManager.default.fileExists(atPath: folder.path) else { return [] }
        let keys: Set<URLResourceKey> = [.isRegularFileKey, .isDirectoryKey]
        return try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: Array(keys)).filter { entry in
            let name = entry.lastPathComponent
            guard !name.hasPrefix("."), !Self.leftOut.contains(name), let values = try? entry.resourceValues(forKeys: keys) else { return false }
            return values.isRegularFile == true || values.isDirectory == true
        }
    }
}
