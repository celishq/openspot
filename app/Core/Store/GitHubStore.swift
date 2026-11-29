import Foundation

public struct GitHubStore: Hashable, Sendable {
    struct Record: Codable, Equatable {
        let commit: String
        let checked: Date
    }

    static let checkEvery: TimeInterval = 3600
    static let archiveLimit = 200 << 20
    private static let tar = URL(fileURLWithPath: "/usr/bin/tar")

    public let link: GitHubLink
    public let folder: URL

    public init(link: GitHubLink, folder: URL) {
        self.link = link
        self.folder = folder
    }

    public static func resolve(_ text: String, fetch: Fetch) async throws -> GitHubLink {
        let readings = GitHubLink.readings(of: text)
        guard !readings.isEmpty else {
            throw SpotError.failed(1, "Openspot cannot read \(text) as a GitHub link. Give one such as https://github.com/celishq/openspot/tree/main/examples.")
        }
        let session = fetch.session()
        defer { session.finishTasksAndInvalidate() }
        for link in readings where try await commit(of: link, fetch: fetch, in: session) != nil {
            return link
        }
        throw SpotError.failed(1, "GitHub has no public repository or branch at \(text).")
    }

    static func commit(of link: GitHubLink, fetch: Fetch, in session: URLSession) async throws -> String? {
        let answer = await fetch.answer(link.commitAddress.absoluteString, method: "GET", headers: ["Accept": "application/vnd.github.sha"], body: nil, in: session)
        switch answer {
        case .answered(200, _, _, let body):
            let commit = body.trimmingCharacters(in: .whitespacesAndNewlines)
            guard commit.count == 40, commit.allSatisfy(\.isHexDigit) else { throw SpotError.fault("GitHub gave no commit for \(link.text).") }
            return commit
        case .answered(404, _, _, _), .answered(422, _, _, _):
            return nil
        case .answered(403, _, _, _), .answered(429, _, _, _):
            throw SpotError.fault("GitHub turned Openspot away for now, since it limits each Mac to 60 asks an hour. Try again in an hour.")
        case .answered(let status, _, _, _):
            throw SpotError.fault("GitHub answered \(status) for \(link.text).")
        case .failed(_, let message):
            throw SpotError.fault(message)
        }
    }

    func isKept() -> Bool {
        var isFolder: ObjCBool = false
        return FileManager.default.fileExists(atPath: folder.path, isDirectory: &isFolder) && isFolder.boolValue
    }

    private var recordURL: URL {
        folder.deletingLastPathComponent().appendingPathComponent(".\(folder.lastPathComponent).json")
    }

    func discard() throws {
        for url in [folder, recordURL] where FileManager.default.fileExists(atPath: url.path) {
            try FileManager.default.removeItem(at: url)
        }
    }

    func readRecord() -> Record? {
        (try? Data(contentsOf: recordURL)).flatMap { try? JSONDecoder().decode(Record.self, from: $0) }
    }

    private func write(_ record: Record) throws {
        try FileManager.default.createDirectory(at: recordURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(record).write(to: recordURL, options: .atomic)
    }

    @discardableResult
    public func refresh(fetch: Fetch, now: Date, force: Bool = false) async throws -> Bool {
        let record = readRecord()
        if !force, isKept(), let record, now.timeIntervalSince(record.checked) < Self.checkEvery { return false }
        let session = fetch.session()
        defer { session.finishTasksAndInvalidate() }
        guard let commit = try await Self.commit(of: link, fetch: fetch, in: session) else {
            throw SpotError.fault("GitHub has no public repository or branch at \(link.text).")
        }
        if isKept(), record?.commit == commit {
            try write(Record(commit: commit, checked: now))
            return false
        }
        try await take(commit, fetch: fetch, in: session)
        try write(Record(commit: commit, checked: now))
        return true
    }

    private func take(_ commit: String, fetch: Fetch, in session: URLSession) async throws {
        let parent = folder.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: parent, withIntermediateDirectories: true)
        let work = try FileManager.default.url(for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: parent, create: true)
        defer { try? FileManager.default.removeItem(at: work) }
        let archive = work.appendingPathComponent("archive.tar.gz")
        try await download(link.archiveAddress(at: commit), to: archive, wait: fetch.wait, in: session)
        let unpacked = work.appendingPathComponent("unpacked", isDirectory: true)
        try FileManager.default.createDirectory(at: unpacked, withIntermediateDirectories: true)
        do {
            _ = try await ScriptProcess.output(url: Self.tar, arguments: ["-xzf", archive.path, "-C", unpacked.path])
        } catch {
            throw SpotError.fault("Openspot cannot unpack \(link.text) from GitHub.")
        }
        let tops = try FileManager.default.contentsOfDirectory(at: unpacked, includingPropertiesForKeys: nil).filter { !$0.lastPathComponent.hasPrefix(".") }
        guard tops.count == 1, let top = tops.first else { throw SpotError.fault("GitHub gave an archive of \(link.text) that Openspot cannot read.") }
        let root = link.path.isEmpty ? top : top.appendingPathComponent(link.path, isDirectory: true)
        guard FileManager.default.fileExists(atPath: root.path) else { throw SpotError.fault("\(link.owner)/\(link.repo) has no folder \(link.path).") }
        let kept = work.appendingPathComponent("kept", isDirectory: true)
        let count = try Self.place(Self.spotFolders(in: root), in: kept)
        guard count > 0 else {
            throw SpotError.fault("\(link.text) has no spot folder, so it cannot be a store. Give a link to a folder that holds a folder such as weather.spot.")
        }
        try Task.checkCancellation()
        if isKept() { try FileManager.default.moveItem(at: folder, to: work.appendingPathComponent("old", isDirectory: true)) }
        try FileManager.default.moveItem(at: kept, to: folder)
    }

    private func download(_ address: URL, to file: URL, wait: TimeInterval, in session: URLSession) async throws {
        let request = URLRequest(url: address, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: wait)
        let saved: URL
        let response: URLResponse
        do {
            (saved, response) = try await session.download(for: request)
        } catch {
            throw SpotError.fault("Openspot cannot reach GitHub: \(error.localizedDescription)")
        }
        guard (response as? HTTPURLResponse)?.statusCode == 200 else {
            throw SpotError.fault("GitHub gave no archive of \(link.text).")
        }
        let size = (try FileManager.default.attributesOfItem(atPath: saved.path)[.size] as? Int) ?? 0
        guard size <= Self.archiveLimit else {
            throw SpotError.fault("\(link.owner)/\(link.repo) is over \(Self.archiveLimit >> 20) MB, the most a store takes. Give a link to its folder of spots.")
        }
        try FileManager.default.moveItem(at: saved, to: file)
    }

    static func spotFolders(in root: URL) -> [URL] {
        if root.pathExtension == SpotPackage.fileExtension { return [root] }
        var found: [URL] = []
        let walk = FileManager.default.enumerator(at: root, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles])
        while let url = walk?.nextObject() as? URL {
            guard (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true, url.pathExtension == SpotPackage.fileExtension else { continue }
            found.append(url)
            walk?.skipDescendants()
        }
        let base = root.standardizedFileURL.pathComponents.count
        return found.sorted { one, other in
            let depths = (one.standardizedFileURL.pathComponents.count - base, other.standardizedFileURL.pathComponents.count - base)
            return depths.0 != depths.1 ? depths.0 < depths.1 : one.path < other.path
        }
    }

    private static func place(_ spots: [URL], in kept: URL) throws -> Int {
        try FileManager.default.createDirectory(at: kept, withIntermediateDirectories: true)
        var taken = Set<String>()
        for spot in spots {
            let stem = SpotID(path: spot.lastPathComponent).name
            let name = taken.contains(stem) ? SpotID.free(after: stem, isTaken: taken.contains) : stem
            taken.insert(name)
            let target = kept.appendingPathComponent(SpotID(path: name).folderName, isDirectory: true)
            try FileManager.default.moveItem(at: spot, to: target)
            try SpotSource.rename(target, from: stem)
        }
        return taken.count
    }
}
