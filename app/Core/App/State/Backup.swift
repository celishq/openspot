import Foundation

public struct Backup: Equatable, Sendable {
    public static let pathExtension = "openspot-backup"
    static let factsName = "backup.json"

    public let url: URL

    public init(url: URL) {
        self.url = url
    }

    static func named(in folder: URL, made: Date) -> Backup {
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
        return Backup(url: url)
    }

    func write(_ facts: BackupFacts) throws {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(facts).write(to: url.appendingPathComponent(Self.factsName))
    }

    func entries() throws -> [URL] {
        try FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: nil).filter { $0.lastPathComponent != Self.factsName }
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

    public static func list(in folder: URL) throws -> [(backup: Backup, facts: BackupFacts)] {
        let found: [(backup: Backup, facts: BackupFacts)] = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == pathExtension }
            .compactMap { url in (try? Backup(url: url).facts()).map { (backup: Backup(url: url), facts: $0) } }
        return found.sorted { left, right in
            guard left.facts.made == right.facts.made else { return left.facts.made > right.facts.made }
            let name = { (backup: Backup) in backup.url.deletingPathExtension().lastPathComponent }
            return name(left.backup).localizedStandardCompare(name(right.backup)) == .orderedDescending
        }
    }

    public static func keep(_ count: Int, in folder: URL, trash: (URL) throws -> Void) throws {
        for old in try list(in: folder).dropFirst(max(count, 1)) { try trash(old.backup.url) }
    }
}
