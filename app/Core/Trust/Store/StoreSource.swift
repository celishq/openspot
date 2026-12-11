import Foundation

public enum StoreSource: Hashable, Sendable {
    static let chopsName = ".chops"

    case builtIn(URL)
    case folder(URL)
    case file(URL, hash: String)
    case github(GitHubImport)
    case relay(RelayStore)

    public init(url: URL) {
        self = .folder(Self.standard(url))
    }

    public init(file url: URL) throws {
        let package = try SpotPackage(contentsOf: url)
        let hash = FileHash.hex(of: Data((SpotDigest(package.files).hash + (package.proof?.text ?? "")).utf8))
        let staged = Self.staged(hash)
        if !package.files.allSatisfy({ FileManager.default.fileExists(atPath: staged.appendingPathComponent($0.path).path) }) {
            try? FileManager.default.removeItem(at: staged)
            let work = staged.deletingLastPathComponent().appendingPathComponent("\(hash)-\(UUID().uuidString)", isDirectory: true)
            try package.add(to: work)
            if let proof = package.proof { Proofs(url: work.appendingPathComponent(Self.chopsName, isDirectory: true)).keepChops(of: proof) { package.blobs[$0] } }
            do {
                try FileManager.default.moveItem(at: work, to: staged)
            } catch {
                try? FileManager.default.removeItem(at: work)
                if !FileManager.default.fileExists(atPath: staged.path) { throw error }
            }
        }
        self = .file(URL(fileURLWithPath: url.standardizedFileURL.path), hash: hash)
    }

    static func chops(beside spot: URL) -> Proofs {
        Proofs(url: spot.deletingLastPathComponent().appendingPathComponent(chopsName, isDirectory: true))
    }

    private static func staged(_ hash: String) -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("openspot-opened/\(hash)", isDirectory: true)
    }

    private static func standard(_ url: URL) -> URL {
        URL(fileURLWithPath: url.standardizedFileURL.path, isDirectory: true)
    }

    public var url: URL {
        switch self {
        case .builtIn(let url), .folder(let url), .file(let url, _): url
        case .github(let store): store.folder
        case .relay(let store): store.folder
        }
    }

    private var folder: URL {
        switch self {
        case .builtIn(let url), .folder(let url): url
        case .github(let store): store.folder
        case .relay(let store): store.folder
        case .file(_, let hash): Self.staged(hash)
        }
    }

    public var symbol: String {
        switch self {
        case .builtIn: "sparkles"
        case .folder: "folder"
        case .file: "doc"
        case .github, .relay: "globe"
        }
    }

    public var canRemove: Bool {
        switch self {
        case .folder: true
        case .builtIn, .file, .github, .relay: false
        }
    }

    public var name: String {
        switch self {
        case .builtIn: "Openspot"
        case .folder(let url), .file(let url, _): url.lastPathComponent
        case .github(let store): store.link.name
        case .relay(let store): store.name
        }
    }

    public var from: String {
        if case .github(let store) = self { return "\(store.link.owner)/\(store.link.repo)" }
        return name
    }

    public var address: String {
        if case .github(let store) = self { return store.link.address }
        if case .relay(let store) = self { return store.relay.absoluteString }
        return url.path
    }

    public var relay: RelayStore? {
        if case .relay(let store) = self { return store }
        return nil
    }

    public var isFile: Bool {
        if case .file = self { true } else { false }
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

    var table: ConfigDocument.Table {
        ConfigDocument.Table("stores", [("path", .string(url.path))])
    }

    public func readState(failure: StoreFault? = nil, hasSpots: Bool = true) -> StoreState {
        if let relay {
            if let failure { return .failed(failure) }
            guard relay.holdsCopy() else { return .loading }
            return hasSpots ? .ready : .empty
        }
        guard canRemove, !exists() else { return .ready }
        return .gone
    }

    public func exists() -> Bool {
        var isFolder: ObjCBool = false
        return FileManager.default.fileExists(atPath: url.path, isDirectory: &isFolder) && isFolder.boolValue
    }

    public func spots() -> [SpotFile] {
        guard case .folder = self else { return (try? SpotsFolder(url: folder).scan())?.files ?? [] }
        let root = folder.resolvingSymlinksInPath().path
        var parents: [URL] = []
        for spot in GitHubImport.spotFolders(in: folder) {
            let inside = spot.deletingLastPathComponent().resolvingSymlinksInPath().path.dropFirst(root.count)
            let parent = inside.isEmpty ? folder : folder.appendingPathComponent(String(inside.drop { $0 == "/" }), isDirectory: true)
            if !parents.contains(parent) { parents.append(parent) }
        }
        return parents.flatMap { (try? SpotsFolder(url: $0).scan())?.files ?? [] }
    }

    public func link(of spot: URL) -> URL? {
        switch self {
        case .builtIn:
            return URL(string: "https://\(OpenspotSite.host)/spot/\(SpotID(path: spot.lastPathComponent).name)")
        case .github(let store) where store.link.isOneSpot:
            var parts = URLComponents(string: "https://\(OpenspotSite.host)/install")
            parts?.percentEncodedQueryItems = [URLQueryItem(name: "from", value: store.link.address.addingPercentEncoding(withAllowedCharacters: .alphanumerics.union(CharacterSet(charactersIn: "-._~"))))]
            return parts?.url
        case .github, .folder, .file, .relay:
            return nil
        }
    }

    func origin(of spot: URL, named name: String) throws -> SpotSource {
        switch self {
        case .builtIn: return .builtIn(spot)
        case .folder: return .folder(spot)
        case .github(let store): return .github(store, spot: spot.lastPathComponent)
        case .file(let url, _): return .file(url)
        case .relay(let store):
            guard let listing = store.listing(named: spot.lastPathComponent) else {
                throw SpotError.failed(1, "The store lists no release of \(name), so Openspot installed nothing. Open the Store again, then try again.")
            }
            return .relay(event: listing.event)
        }
    }

    func readPackage() throws -> SpotPackage? {
        guard case .file = self else { return nil }
        let roots = try FileManager.default.contentsOfDirectory(atPath: folder.path).filter { !$0.hasPrefix(".") }
        return try SpotPackage(paths: roots, in: folder)
    }

    public func find(_ id: String) -> URL? {
        spots().first { $0.id == id }?.spots.first?.url.deletingLastPathComponent()
    }

    public static func read(_ text: String) throws -> StoreSource {
        let expanded = (text as NSString).expandingTildeInPath
        guard expanded.hasPrefix("/") else {
            guard namesImport(text) else { throw SpotError.failed(1, "\(text) is not a folder. Give the full path of a folder that holds a folder such as weather.spot.") }
            throw SpotError.failed(1, "A GitHub link is no longer a store, so Openspot added nothing. To import its spots, run `openspot store open --file \(text)`.")
        }
        let source = StoreSource(url: URL(fileURLWithPath: expanded))
        guard source.exists() else { throw SpotError.failed(1, "Openspot cannot find \(source.url.path).") }
        return source
    }

    public static func named(_ text: String, in stores: [StoreSource]) -> StoreSource? {
        let expanded = (text as NSString).expandingTildeInPath
        guard expanded.hasPrefix("/") else { return nil }
        return stores.first { $0 == StoreSource(url: URL(fileURLWithPath: expanded)) }
    }

    public func add(to config: ConfigFile) throws -> String {
        let count = spots().count
        guard count > 0 else {
            throw SpotError.failed(1, "\(name) has no spot folder, so it cannot be a store. Pick a folder that holds a folder such as weather.spot.")
        }
        _ = try config.change { $0.add(store: self) }
        return "Added the store \(name) with \(count) \(count == 1 ? "spot" : "spots").\n"
    }

    public static func remove(_ text: String, from config: ConfigFile) throws -> String {
        guard let source = named(text, in: config.read().stores) else {
            throw SpotError.failed(1, "\(text) is not a store. Run `openspot store folders` to see each one.")
        }
        _ = try config.change { $0.remove(store: source) }
        return "Removed the store \(source.name).\n"
    }
}
