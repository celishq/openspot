import Foundation

public enum SpotSource: Equatable, Sendable {
    case git(String)
    case folder(URL)
    case file(URL)
    case github(GitHubImport, spot: String)
    case relay(event: String, store: String)
    case remoteSpot(RemoteSpot, title: String?)

    private static let githubPrefix = "github:"
    private static let relayPrefix = "store:"
    private static let titleMark: Character = "#"
    private static let git = URL(fileURLWithPath: "/usr/bin/git")

    public init(text: String, place: URL) {
        let url = URL(typed: text, in: place)
        var isFolder: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isFolder) else {
            let parts = text.split(separator: Self.titleMark, maxSplits: 1, omittingEmptySubsequences: false).map(String.init)
            if let remote = try? RemoteSpot(text: parts[0]) {
                self = .remoteSpot(remote, title: parts.dropFirst().first)
                return
            }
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

    init(recorded text: String, fetched: URL) {
        if text.hasPrefix(Self.relayPrefix), let cut = text.lastIndex(of: "#") {
            self = .relay(event: String(text[text.index(after: cut)...]), store: String(text[text.index(text.startIndex, offsetBy: Self.relayPrefix.count)..<cut]))
            return
        }
        if text.hasPrefix(Self.githubPrefix), let cut = text.lastIndex(of: "#"),
           let link = GitHubLink(recorded: String(text[text.index(text.startIndex, offsetBy: Self.githubPrefix.count)..<cut])) {
            self = .github(GitHubImport(link: link, fetchedIn: fetched), spot: String(text[text.index(after: cut)...]))
            return
        }
        self.init(text: text, place: URL(fileURLWithPath: "/", isDirectory: true))
    }

    var isFile: Bool {
        if case .file = self { true } else { false }
    }

    var isPublished: Bool {
        switch self {
        case .git, .github, .relay, .remoteSpot: true
        case .folder, .file: false
        }
    }

    public var text: String {
        switch self {
        case .git(let text): text
        case .folder(let url), .file(let url): url.path
        case .github(let store, let spot): Self.githubPrefix + store.link.recorded + "#" + spot
        case .relay(let event, let store): Self.relayPrefix + store + "#" + event
        case .remoteSpot(let remote, let title): remote.url.absoluteString + (title.map { "\(Self.titleMark)\($0)" } ?? "")
        }
    }

    var argument: String {
        guard case .remoteSpot(let remote, let title?) = self else { return text }
        return "\(remote.url.absoluteString) --name '\(title)'"
    }

    func isRecorded(as recorded: String) -> Bool {
        if case .remoteSpot(let remote, _) = self, recorded == remote.url.absoluteString { return true }
        return recorded == text
    }

    static let unlisted = SpotError.fault("The Store lists no release of it, so Openspot added nothing.")

    static func folderName(recorded text: String) -> String {
        text.hasPrefix(githubPrefix) ? String(text[text.index(after: text.lastIndex(of: "#") ?? text.startIndex)...]) : URL(fileURLWithPath: text).lastPathComponent
    }

    private func local(in relay: RelayStore?) -> URL? {
        switch self {
        case .folder(let url), .file(let url): url
        case .github(let store, let spot): store.folder.appendingPathComponent(spot, isDirectory: true)
        case .relay(let event, _): relay.flatMap { store in store.copy.listing(event: event).map { store.folder.appendingPathComponent($0.folder, isDirectory: true) } }
        case .git, .remoteSpot: nil
        }
    }

    func readFolderName() -> String? {
        switch self {
        case .git(let text): try? Self.name(of: text)
        case .folder(let url): Self.spotName(url.lastPathComponent)
        case .github(_, let spot): Self.spotName(spot)
        case .relay: nil
        case .remoteSpot(let remote, let title): Self.spotName(title.map(NewSpot.slug) ?? remote.id)
        case .file(let url): (try? SpotPackage(contentsOf: url).roots).flatMap { $0.count == 1 ? $0.first : nil }
        }
    }

    func find(in relay: RelayStore?) -> URL? {
        var isFolder: ObjCBool = false
        guard case .relay = self, let url = local(in: relay) else { return nil }
        return FileManager.default.fileExists(atPath: url.path, isDirectory: &isFolder) && isFolder.boolValue ? url : nil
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
        fetch: Fetch = Fetch(),
        account: AccountStore?,
        authorize: Authorization?,
        landing: SpotLanding = .add(nil),
        replacing old: [String] = [],
        discard: (URL) throws -> Void = { try FileManager.default.trashItem(at: $0, resultingItemURL: nil) },
        check: (URL, [String]) throws -> Void = { _, _ in }
    ) async throws -> (commit: String?, paths: [String]) {
        let replacing = old + landing.cleared
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let work = try FileManager.default.url(for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: folder, create: true)
        defer { try? FileManager.default.removeItem(at: work) }
        let (commit, staged) = try await stage(in: work, from: folder, at: commit, base: base, relay: relay, network: network, fetch: fetch, account: account, authorize: authorize, naming: landing.folder, replacing: replacing)
        try check(work, staged)
        let paths = try Self.renaming(staged, in: work, as: landing.folder)
        if case .relay = self, let root = paths.first { try Manifest.name(id: SpotID(path: root).name, in: work.appendingPathComponent(root, isDirectory: true)) }
        try Task.checkCancellation()
        let kept = paths.filter { Self.isSame(work.appendingPathComponent($0), folder.appendingPathComponent($0)) }
        let wholes = replacing.filter { old in !paths.contains { $0.hasPrefix(old + "/") } }
        let parts = paths.filter { path in replacing.contains { path.hasPrefix($0 + "/") } }
        let walked = landing.cleared.filter { !wholes.contains($0) && !paths.contains($0) }
        let leftovers = try SpotDigest(walking: walked, in: folder).written.files.map(\.path).filter { !paths.contains($0) }
        let added = Dictionary(uniqueKeysWithValues: paths.filter { !kept.contains($0) }.compactMap { path in
            (try? folder.appendingPathComponent(path).resourceValues(forKeys: [.addedToDirectoryDateKey]).addedToDirectoryDate).map { (path, $0) }
        })
        for path in wholes + parts + leftovers where !kept.contains(path) && FileManager.default.fileExists(atPath: folder.appendingPathComponent(path).path) {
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
        in work: URL, from folder: URL, at commit: String?, base: [String: String], relay: RelayStore?, network: StoreNetwork?, fetch: Fetch, account: AccountStore?, authorize: Authorization?, naming: String?, replacing: [String]
    ) async throws -> (commit: String?, paths: [String]) {
        switch self {
        case .remoteSpot(let remote, let title):
            guard let name = readFolderName() else { throw SpotError.fault("\(remote.url.absoluteString) names no spot.") }
            try Self.checkFree([naming ?? name], in: folder, replacing: replacing)
            let own = replacing.first.map { Authorization.reading(Set(Manifest(folder: folder.appendingPathComponent($0, isDirectory: true)).authorizedHosts.keys), as: account) }
            try await remote.write(as: name, titled: title, in: work, through: fetch, authorize: own ?? authorize)
            return (nil, [name])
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
        case .folder, .github, .relay:
            if case .relay(let event, _) = self {
                guard let relay, let listing = relay.copy.listing(event: event) else { throw Self.unlisted }
                guard let network else { throw ServerFault.noNetwork }
                try await relay.copy.get(listing.folder, network: network)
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
              FileManager.default.isProgram(atPath: one.path) == FileManager.default.isProgram(atPath: other.path)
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
            throw SpotError.fault("The spots folder has \(name) already. Add `--replace` to move yours to the Trash and take this one.")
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
