import Foundation

public enum SpotSource: Equatable, Sendable {
    case git(String)
    case folder(URL)
    case file(URL)
    case builtIn(URL)
    case github(GitHubImport, spot: String)
    case relay(event: String)

    private static let builtInPrefix = "openspot:"
    private static let githubPrefix = "github:"
    private static let relayPrefix = "store:"
    private static let git = URL(fileURLWithPath: "/usr/bin/git")

    public init(text: String, place: URL) {
        let expanded = (text as NSString).expandingTildeInPath
        let url = expanded.hasPrefix("/") ? URL(fileURLWithPath: expanded) : place.appendingPathComponent(expanded)
        var isFolder: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isFolder) else {
            self = .git(text)
            return
        }
        let path = url.standardizedFileURL
        if !isFolder.boolValue || path.pathExtension == SpotPackage.fileExtension {
            self = .file(path)
        } else if FileManager.default.fileExists(atPath: path.appendingPathComponent(".git").path) {
            self = .git(path.path)
        } else {
            self = .folder(path)
        }
    }

    init(recorded text: String, builtIn: StoreSource?, fetched: URL) {
        if text.hasPrefix(Self.relayPrefix) {
            self = .relay(event: String(text.dropFirst(Self.relayPrefix.count)))
            return
        }
        if text.hasPrefix(Self.githubPrefix), let cut = text.lastIndex(of: "#"),
           let link = GitHubLink(recorded: String(text[text.index(text.startIndex, offsetBy: Self.githubPrefix.count)..<cut])) {
            self = .github(GitHubImport(link: link, fetchedIn: fetched), spot: String(text[text.index(after: cut)...]))
            return
        }
        guard text.hasPrefix(Self.builtInPrefix), let builtIn else {
            self.init(text: text, place: URL(fileURLWithPath: "/", isDirectory: true))
            return
        }
        self = .builtIn(builtIn.url.appendingPathComponent(String(text.dropFirst(Self.builtInPrefix.count)), isDirectory: true))
    }

    var isPublished: Bool {
        switch self {
        case .git, .github, .relay: true
        case .folder, .file, .builtIn: false
        }
    }

    public var text: String {
        switch self {
        case .git(let text): text
        case .folder(let url), .file(let url): url.path
        case .builtIn(let url): Self.builtInPrefix + url.lastPathComponent
        case .github(let store, let spot): Self.githubPrefix + store.link.recorded + "#" + spot
        case .relay(let event): Self.relayPrefix + event
        }
    }

    static func folderName(recorded text: String) -> String {
        text.hasPrefix(githubPrefix) ? String(text[text.index(after: text.lastIndex(of: "#") ?? text.startIndex)...]) : URL(fileURLWithPath: text).lastPathComponent
    }

    private func local(in relay: RelayStore?) -> URL? {
        switch self {
        case .folder(let url), .file(let url), .builtIn(let url): url
        case .github(let store, let spot): store.folder.appendingPathComponent(spot, isDirectory: true)
        case .relay(let event): relay.flatMap { store in store.listing(event: event).map { store.folder.appendingPathComponent($0.folder, isDirectory: true) } }
        case .git: nil
        }
    }

    func readFolderName() -> String? {
        switch self {
        case .git(let text): try? Self.name(of: text)
        case .folder(let url), .builtIn(let url): Self.spotName(url.lastPathComponent)
        case .github(_, let spot): Self.spotName(spot)
        case .relay: nil
        case .file(let url): (try? SpotPackage(contentsOf: url).roots).flatMap { $0.count == 1 ? $0.first : nil }
        }
    }

    func find(in relay: RelayStore?) -> URL? {
        var isFolder: ObjCBool = false
        if case .github = self { return nil }
        guard let url = local(in: relay) else { return nil }
        return FileManager.default.fileExists(atPath: url.path, isDirectory: &isFolder) && isFolder.boolValue ? url : nil
    }

    var isBuiltIn: Bool {
        if case .builtIn = self { return true }
        return false
    }

    func revision(in relay: RelayStore?) throws -> SpotRevision? {
        try find(in: relay).map { try SpotRevision(of: $0) }
    }

    func add(
        to folder: URL,
        at commit: String?,
        base: [String: String],
        relay: RelayStore? = nil,
        network: StoreNetwork? = nil,
        naming: String? = nil,
        replacing: [String] = [],
        discard: (URL) throws -> Void = { try FileManager.default.trashItem(at: $0, resultingItemURL: nil) },
        check: (URL, [String]) throws -> Void = { _, _ in }
    ) async throws -> (commit: String?, paths: [String]) {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let work = try FileManager.default.url(for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: folder, create: true)
        defer { try? FileManager.default.removeItem(at: work) }
        let (commit, staged) = try await stage(in: work, from: folder, at: commit, base: base, relay: relay, network: network, naming: naming, replacing: replacing)
        try check(work, staged)
        let paths = try Self.renaming(staged, in: work, as: naming)
        try Task.checkCancellation()
        let kept = paths.filter { Self.isSame(work.appendingPathComponent($0), folder.appendingPathComponent($0)) }
        let wholes = replacing.filter { old in !paths.contains { $0.hasPrefix(old + "/") } }
        let parts = paths.filter { path in replacing.contains { path.hasPrefix($0 + "/") } }
        let added = Dictionary(uniqueKeysWithValues: paths.filter { !kept.contains($0) }.compactMap { path in
            (try? folder.appendingPathComponent(path).resourceValues(forKeys: [.addedToDirectoryDateKey]).addedToDirectoryDate).map { (path, $0) }
        })
        for path in wholes + parts where !kept.contains(path) && FileManager.default.fileExists(atPath: folder.appendingPathComponent(path).path) {
            try discard(folder.appendingPathComponent(path))
        }
        for path in paths where !kept.contains(path) {
            let target = folder.appendingPathComponent(path)
            try FileManager.default.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
            try FileManager.default.moveItem(at: work.appendingPathComponent(path), to: target)
            if let date = added[path] { try? target.take(added: date) }
            target.dropQuarantine()
        }
        for root in Set(paths.compactMap { $0.split(separator: "/").first.map(String.init) }) {
            let proof = work.appendingPathComponent(root).appendingPathComponent(SpotProof.folder)
            guard FileManager.default.fileExists(atPath: proof.path) else { continue }
            let target = folder.appendingPathComponent(root).appendingPathComponent(SpotProof.folder)
            if FileManager.default.fileExists(atPath: target.path) { try FileManager.default.removeItem(at: target) }
            try FileManager.default.moveItem(at: proof, to: target)
        }
        return (commit, paths)
    }

    private func stage(
        in work: URL, from folder: URL, at commit: String?, base: [String: String], relay: RelayStore?, network: StoreNetwork?, naming: String?, replacing: [String]
    ) async throws -> (commit: String?, paths: [String]) {
        switch self {
        case .git(let text):
            if text.hasPrefix("/"), !FileManager.default.fileExists(atPath: text) { throw SpotError.fault("Openspot cannot find \(text).") }
            let name = try Self.name(of: text)
            try Self.checkFree([name], in: folder, replacing: replacing)
            let clone = work.appendingPathComponent(name)
            do {
                try await Self.run(["clone", "--quiet", text, clone.path], base: base)
                if let commit { try await Self.run(["-C", clone.path, "checkout", "--quiet", "--detach", commit], base: base) }
                let head = try await Self.run(["-C", clone.path, "rev-parse", "HEAD"], base: base).trimmingCharacters(in: .whitespacesAndNewlines)
                try FileManager.default.removeItem(at: clone.appendingPathComponent(".git"))
                return (head, [name])
            } catch let error as SpotError {
                throw SpotError.fault("Openspot cannot add \(text). \(error.reason)")
            }
        case .folder, .builtIn, .github, .relay:
            if case .relay(let event) = self, let relay, let listing = relay.listing(event: event) {
                guard let network else { throw StoreFault.noNetwork }
                try await relay.get(listing.folder, network: network)
            }
            guard let url = local(in: relay) else { return (nil, []) }
            if case .github(let found, _) = self, !FileManager.default.fileExists(atPath: url.path) {
                throw SpotError.fault("Openspot fetches nothing from GitHub on its own. To import it again, run `openspot store open --file \(found.link.address)`.")
            }
            let own = Self.spotName(url.lastPathComponent)
            try Self.checkFree([naming ?? own], in: folder, replacing: replacing)
            try FileManager.default.copyItem(at: url, to: work.appendingPathComponent(own))
            return (nil, [own])
        case .file(let url):
            let spot = try SpotPackage(contentsOf: url)
            let paths = spot.files.map(\.path)
            try spot.add(to: work)
            let changed = paths.filter { !Self.isSame(work.appendingPathComponent($0), folder.appendingPathComponent($0)) }
            if Self.root(renaming: paths, as: naming) != nil { return (nil, paths) }
            try Self.checkFree(changed.filter { path in !replacing.contains { path.hasPrefix($0 + "/") } }, in: folder, replacing: replacing)
            return (nil, paths)
        }
    }

    private static func root(renaming paths: [String], as naming: String?) -> (old: String, new: String)? {
        guard let naming else { return nil }
        let roots = Set(paths.compactMap { $0.split(separator: "/").first.map(String.init) })
        let new = SpotID(path: naming).folderName
        guard roots.count == 1, let old = roots.first, old != new, (old as NSString).pathExtension == SpotPackage.fileExtension else { return nil }
        return (old, new)
    }

    private static func renaming(_ paths: [String], in work: URL, as naming: String?) throws -> [String] {
        guard let (old, new) = root(renaming: paths, as: naming) else { return paths }
        try FileManager.default.moveItem(at: work.appendingPathComponent(old), to: work.appendingPathComponent(new))
        return paths.map { path in
            var parts = path.split(separator: "/").map(String.init)
            parts[0] = new
            return parts.joined(separator: "/")
        }
    }

    private static func isSame(_ one: URL, _ other: URL) -> Bool {
        var isFolder: ObjCBool = false
        guard FileManager.default.fileExists(atPath: other.path, isDirectory: &isFolder), !isFolder.boolValue,
              FileManager.default.isExecutableFile(atPath: one.path) == FileManager.default.isExecutableFile(atPath: other.path)
        else { return false }
        return FileManager.default.contentsEqual(atPath: one.path, andPath: other.path)
    }

    private static func spotName(_ name: String) -> String {
        (name as NSString).pathExtension == SpotPackage.fileExtension ? name : name + "." + SpotPackage.fileExtension
    }

    private static func name(of text: String) throws -> String {
        var path = text
        while path.hasSuffix("/") { path.removeLast() }
        if path.hasSuffix("/.git") { path.removeLast(5) }
        if path.hasSuffix(".git") { path.removeLast(4) }
        guard let name = path.split(whereSeparator: { $0 == "/" || $0 == ":" }).last.map(String.init), !name.hasPrefix(".") else {
            throw SpotError.fault("Openspot cannot name a folder for \(text). Give the URL of a git repository.")
        }
        return spotName(name)
    }

    private static func checkFree(_ paths: [String], in folder: URL, replacing: [String]) throws {
        for path in paths where !replacing.contains(path) && FileManager.default.fileExists(atPath: folder.appendingPathComponent(path).path) {
            let name = SpotID(path: path).name
            throw SpotError.fault("The spots folder has \(name) already. Run `openspot spot remove \(name)` first, or move it away.")
        }
    }

    @discardableResult
    private static func run(_ arguments: [String], base: [String: String]) async throws -> String {
        let printed: String
        do {
            printed = try await ScriptProcess.output(url: git, arguments: arguments, base: base.merging(["GIT_TERMINAL_PROMPT": "0"]) { _, new in new })
        } catch SpotError.failed(let code, let line, _) {
            throw SpotError.fault(line.isEmpty ? "git stopped with code \(code)." : line)
        } catch is CocoaError {
            throw SpotError.fault("Openspot cannot start git. Run `xcode-select --install`, then try again.")
        }
        try Task.checkCancellation()
        return printed
    }
}
