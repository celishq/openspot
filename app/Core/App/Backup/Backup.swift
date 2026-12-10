import Foundation

public struct Backup: Equatable, Sendable {
    public static let pathExtension = "openspot-backup"
    static let factsName = "backup.json"
    static let leftOut: Set<String> = ["logs", "Clipboard"]

    public let url: URL

    public init(url: URL) {
        self.url = url
    }

    public static func make(of state: URL, in folder: URL, facts: BackupFacts) throws -> Backup {
        let backup = Backup(url: free(in: folder, made: facts.made))
        let files = FileManager.default
        try files.createDirectory(at: backup.url, withIntermediateDirectories: true)
        do {
            let inside = backup.url.resolvingSymlinksInPath().path
            for entry in try kept(in: state) where !inside.hasPrefix(entry.resolvingSymlinksInPath().path + "/") {
                try files.copyItem(at: entry, to: backup.url.appendingPathComponent(entry.lastPathComponent))
            }
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            try encoder.encode(facts).write(to: backup.url.appendingPathComponent(factsName))
        } catch {
            try? files.removeItem(at: backup.url)
            throw error
        }
        return backup
    }

    public func facts() throws -> BackupFacts {
        let name = url.deletingPathExtension().lastPathComponent
        guard let data = try? Data(contentsOf: url.appendingPathComponent(Self.factsName)) else {
            throw SpotError.failed(1, "\(name) isn't a backup of Openspot. Choose a file that ends in .\(Self.pathExtension).")
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard let facts = try? decoder.decode(BackupFacts.self, from: data) else {
            throw SpotError.failed(1, "\(name) is damaged, so Openspot can't restore it.")
        }
        guard facts.format <= BackupFacts.current else {
            throw SpotError.failed(1, "This backup comes from a newer Openspot. Update Openspot, then restore it.")
        }
        return facts
    }

    public func restore(into state: URL, trash: (URL) throws -> Void) throws {
        for entry in try Self.kept(in: state) { try trash(entry) }
        let files = FileManager.default
        try files.createDirectory(at: state, withIntermediateDirectories: true)
        for entry in try files.contentsOfDirectory(at: url, includingPropertiesForKeys: nil) where entry.lastPathComponent != Self.factsName {
            try files.copyItem(at: entry, to: state.appendingPathComponent(entry.lastPathComponent))
        }
    }

    public static func keep(_ count: Int, in folder: URL, trash: (URL) throws -> Void) throws {
        let found: [(url: URL, made: Date)] = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == pathExtension }
            .compactMap { url in (try? Backup(url: url).facts()).map { (url: url, made: $0.made) } }
        let newest = found.sorted { left, right in
            guard left.made == right.made else { return left.made > right.made }
            let name = { (url: URL) in url.deletingPathExtension().lastPathComponent }
            return name(left.url).localizedStandardCompare(name(right.url)) == .orderedDescending
        }
        for old in newest.dropFirst(max(count, 1)) { try trash(old.url) }
    }

    static func kept(in state: URL) throws -> [URL] {
        guard FileManager.default.fileExists(atPath: state.path) else { return [] }
        let keys: Set<URLResourceKey> = [.isRegularFileKey, .isDirectoryKey]
        return try FileManager.default.contentsOfDirectory(at: state, includingPropertiesForKeys: Array(keys)).filter { entry in
            let name = entry.lastPathComponent
            guard !name.hasPrefix("."), !leftOut.contains(name), let values = try? entry.resourceValues(forKeys: keys) else { return false }
            return values.isRegularFile == true || values.isDirectory == true
        }
    }

    private static func free(in folder: URL, made: Date) -> URL {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd 'at' HH.mm"
        let name = "Openspot \(formatter.string(from: made))"
        let taken = { (url: URL) in FileManager.default.fileExists(atPath: url.path) }
        var url = folder.appendingPathComponent(name).appendingPathExtension(pathExtension)
        var count = 2
        while taken(url) {
            url = folder.appendingPathComponent("\(name) \(count)").appendingPathExtension(pathExtension)
            count += 1
        }
        return url
    }
}
