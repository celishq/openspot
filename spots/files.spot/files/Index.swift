import CoreServices
import Foundation

/// A file that Spotlight found, with the last time the person opened it.
struct Hit: Equatable {
    let path: String
    let opened: Date?
}

/// What Spotlight knows of the files of a folder.
protocol Index {
    /// The files under a folder whose name has a word that starts with each of these terms, at most `limit` of them. A
    /// term may hold a space or a `*`.
    func named(_ words: [String], in folder: String, limit: Int) -> [Hit]
    /// The files under a folder that the person opened in the last `days` days, at most `limit` of them.
    func opened(withinDays days: Int, in folder: String, limit: Int) -> [Hit]
    /// The files under a folder that came from the web, at most `limit` of them.
    func downloaded(in folder: String, limit: Int) -> [Hit]
    /// The last time the person opened a file, or nil when Spotlight has none.
    func lastOpened(_ path: String) -> Date?
    /// Whether Spotlight indexes the disk of a folder, which costs a process, so it's asked only when a search found
    /// nothing. Spotlight answers for a disk, not for a folder inside one.
    func isOn(for folder: String) -> Bool
}

/// The Mac's Spotlight, asked in this process, so each answer comes as the file's own date.
struct Spotlight: Index {
    func named(_ words: [String], in folder: String, limit: Int) -> [Hit] {
        let terms = words.map { "kMDItemDisplayName == \"\($0)\($0.hasSuffix("*") ? "" : "*")\"cdw" }
        return hits(terms.joined(separator: " && "), in: folder, limit: limit)
    }

    func opened(withinDays days: Int, in folder: String, limit: Int) -> [Hit] {
        hits("kMDItemLastUsedDate >= $time.today(-\(days))", in: folder, limit: limit)
    }

    func downloaded(in folder: String, limit: Int) -> [Hit] {
        hits("kMDItemWhereFroms == \"*\"", in: folder, limit: limit)
    }

    func lastOpened(_ path: String) -> Date? {
        guard let item = MDItemCreate(kCFAllocatorDefault, path as CFString) else { return nil }
        return MDItemCopyAttribute(item, kMDItemLastUsedDate) as? Date
    }

    func isOn(for folder: String) -> Bool {
        let volume = (try? URL(fileURLWithPath: folder).resourceValues(forKeys: [.volumeURLKey]))?.volume?.path ?? folder
        let said = Command.output(of: "/usr/bin/mdutil", ["-s", volume])
        return said.contains("Indexing enabled")
    }

    private func hits(_ text: String, in folder: String, limit: Int) -> [Hit] {
        guard let query = MDQueryCreate(kCFAllocatorDefault, text as CFString, nil, nil) else { return [] }
        MDQuerySetSearchScope(query, [folder] as CFArray, 0)
        MDQuerySetMaxCount(query, limit)
        guard MDQueryExecute(query, CFOptionFlags(kMDQuerySynchronous.rawValue)) else { return [] }
        return (0..<MDQueryGetResultCount(query)).compactMap { index in
            let item = Unmanaged<MDItem>.fromOpaque(MDQueryGetResultAtIndex(query, index)).takeUnretainedValue()
            guard let path = MDItemCopyAttribute(item, kMDItemPath) as? String else { return nil }
            return Hit(path: path, opened: MDItemCopyAttribute(item, kMDItemLastUsedDate) as? Date)
        }
    }
}
