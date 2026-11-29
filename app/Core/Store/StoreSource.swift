import Foundation

public enum StoreSource: Hashable, Sendable {
    case builtIn(URL)
    case folder(URL)
    case file(URL, hash: String)
    case github(GitHubLink, folder: URL)

    public init(url: URL) {
        self = .folder(Self.standard(url))
    }

    public init(file url: URL) throws {
        let package = try SpotPackage(contentsOf: url)
        let hash = SpotDigest(package.files).hash
        let staged = Self.staged(hash)
        if !FileManager.default.fileExists(atPath: staged.path) {
            let work = staged.deletingLastPathComponent().appendingPathComponent("\(hash)-\(UUID().uuidString)", isDirectory: true)
            try package.add(to: work)
            do {
                try FileManager.default.moveItem(at: work, to: staged)
            } catch {
                try? FileManager.default.removeItem(at: work)
                if !FileManager.default.fileExists(atPath: staged.path) { throw error }
            }
        }
        self = .file(URL(fileURLWithPath: url.standardizedFileURL.path), hash: hash)
    }

    private static func staged(_ hash: String) -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("openspot-opened/\(hash)", isDirectory: true)
    }

    private static func standard(_ url: URL) -> URL {
        URL(fileURLWithPath: url.standardizedFileURL.path, isDirectory: true)
    }

    public var url: URL {
        switch self {
        case .builtIn(let url), .folder(let url), .file(let url, _), .github(_, let url): url
        }
    }

    private var folder: URL {
        switch self {
        case .builtIn(let url), .folder(let url), .github(_, let url): url
        case .file(_, let hash): Self.staged(hash)
        }
    }

    public var symbol: String {
        switch self {
        case .builtIn: "sparkles"
        case .folder: "folder"
        case .file: "doc"
        case .github: "globe"
        }
    }

    public var canRemove: Bool {
        switch self {
        case .folder, .github: true
        case .builtIn, .file: false
        }
    }

    public var name: String {
        switch self {
        case .builtIn: "Openspot"
        case .folder(let url), .file(let url, _): url.lastPathComponent
        case .github(let link, _): link.name
        }
    }

    public var from: String {
        if case .github(let link, _) = self { return "\(link.owner)/\(link.repo)" }
        return name
    }

    public var address: String {
        if case .github(let link, _) = self { return link.address }
        return url.path
    }

    public var link: GitHubLink? {
        if case .github(let link, _) = self { return link }
        return nil
    }

    public var isBuiltIn: Bool {
        if case .builtIn = self { return true }
        return false
    }

    public static func builtIn(environment: [String: String]) -> StoreSource? {
        let url = environment["OPENSPOT_STORE"].flatMap { $0.isEmpty ? nil : URL(fileURLWithPath: $0) }
            ?? Bundle.main.resourceURL?.appendingPathComponent("store", isDirectory: true)
        return url.map { .builtIn(standard($0)) }
    }

    public static func all(builtIn: StoreSource?, config: Config) -> [StoreSource] {
        [builtIn].compactMap { $0 } + config.stores
    }

    var table: ConfigDocument.Table {
        guard case .github(let link, _) = self else { return ConfigDocument.Table("stores", [("path", .string(url.path))]) }
        return ConfigDocument.Table("stores", [
            ("github", .string("\(link.owner)/\(link.repo)")), ("ref", link.ref.map { .string($0) }), ("path", link.path.isEmpty ? nil : .string(link.path)),
        ])
    }

    func copy(fetch: Fetch) -> GitHubCopy? {
        guard case .github(let link, let folder) = self else { return nil }
        return GitHubCopy(link: link, folder: folder, fetch: fetch)
    }

    public static func refresh(_ stores: [StoreSource], fetch: Fetch, now: Date) async -> Bool {
        var changed = false
        for store in stores where (try? await store.copy(fetch: fetch)?.refresh(now: now)) == true {
            changed = true
        }
        return changed
    }

    public func exists() -> Bool {
        var isFolder: ObjCBool = false
        return FileManager.default.fileExists(atPath: url.path, isDirectory: &isFolder) && isFolder.boolValue
    }

    public func spots() -> [SpotFile] {
        (try? SpotsFolder(url: folder).scan())?.files ?? []
    }

    func origin(of spot: URL) -> SpotSource {
        switch self {
        case .builtIn: .builtIn(spot)
        case .folder, .github: .folder(spot)
        case .file(let url, _): .file(url)
        }
    }

    func readPackage() throws -> SpotPackage? {
        guard case .file = self else { return nil }
        let roots = try FileManager.default.contentsOfDirectory(atPath: folder.path).filter { !$0.hasPrefix(".") }
        return try SpotPackage(paths: roots, in: folder)
    }

    public func fetch(_ id: String) -> URL? {
        spots().first { $0.id == id }?.spots.first?.url.deletingLastPathComponent()
    }

    public static func add(_ url: URL, to config: ConfigFile) throws -> String {
        let source = StoreSource(url: url)
        guard source.exists() else { throw SpotError.failed(1, "Openspot cannot find \(source.url.path).") }
        let count = source.spots().count
        guard count > 0 else {
            throw SpotError.failed(1, "\(source.name) has no spot folder, so it cannot be a store. Pick a folder that holds a folder such as weather.spot.")
        }
        _ = try config.change { $0.add(store: source) }
        return "Added the store \(source.name) with \(count) \(count == 1 ? "spot" : "spots").\n"
    }

    public static func add(link text: String, to config: ConfigFile, fetch: Fetch, now: Date) async throws -> String {
        let link = try await GitHubCopy.resolve(text, fetch: fetch)
        let source = StoreSource.github(link, folder: config.keptStores.appendingPathComponent(link.folderName, isDirectory: true))
        try await source.copy(fetch: fetch)?.refresh(now: now, force: true)
        let count = source.spots().count
        guard count > 0 else {
            throw SpotError.failed(1, "\(link.text) has no spot folder, so it cannot be a store. Give a link to a folder that holds a folder such as weather.spot.")
        }
        _ = try config.change { $0.add(store: source) }
        return "Added the store \(source.name) with \(count) \(count == 1 ? "spot" : "spots").\n"
    }

    public static func remove(link text: String, from config: ConfigFile) throws -> String {
        let readings = Set(GitHubLink.readings(of: text))
        guard let source = config.read().stores.first(where: { store in store.link.map { readings.contains($0) || $0.address == text } == true }) else {
            throw SpotError.failed(1, "\(text) is not a store. Run `openspot store folders` to see each one.")
        }
        _ = try config.change { $0.remove(store: source) }
        return "Removed the store \(source.name).\n"
    }

    public static func remove(_ url: URL, from config: ConfigFile) throws -> String {
        let source = StoreSource(url: url)
        guard config.read().stores.contains(source) else {
            throw SpotError.failed(1, "\(source.url.path) is not a store. Run `openspot store folders` to see each one.")
        }
        _ = try config.change { $0.remove(store: source) }
        return "Removed the store \(source.name).\n"
    }
}
