import Foundation

/// A disk of named folders and dated files, held in memory.
final class FakeDisk: Disk {
    var folders: [String: [String]] = [:]
    var stamps: [String: Stamp] = [:]
    var sources: [String: String] = [:]

    /// Adds a file to its folder, born and changed so many seconds before a moment.
    func add(_ path: String, added: Double, modified: Double? = nil, before now: Date) {
        folders[(path as NSString).deletingLastPathComponent, default: []].append(path)
        stamps[path] = Stamp(added: now.addingTimeInterval(-added), modified: now.addingTimeInterval(-(modified ?? added)))
    }

    func children(of folder: String) -> [String] { folders[folder] ?? [] }
    func stamp(of path: String) -> Stamp? { stamps[path] }
    func source(of path: String) -> String? { sources[path] }
}

/// A Spotlight that answers from lists, and keeps each search it was asked.
final class FakeIndex: Index {
    var isIndexing = true
    var found: [String] = []
    var recent: [String] = []
    var downloads: [String] = []
    var opens: [String: Date] = [:]
    private(set) var asked: [[String]] = []

    func named(_ words: [String], in folder: String, limit: Int) -> [Hit] {
        asked.append(words)
        return isIndexing ? found.map(hit) : []
    }

    func opened(withinDays days: Int, in folder: String, limit: Int) -> [Hit] { isIndexing ? recent.map(hit) : [] }

    func downloaded(in folder: String, limit: Int) -> [Hit] { isIndexing ? downloads.map(hit) : [] }
    func lastOpened(_ path: String) -> Date? { opens[path] }
    func isOn(for folder: String) -> Bool { isIndexing }

    private func hit(_ path: String) -> Hit { Hit(path: path, opened: opens[path]) }
}

/// Programs that only say what they were asked, one line each, with their stdin after a tab.
final class FakePrograms: Programs {
    private(set) var said: [String] = []

    func run(_ program: String, _ arguments: [String], input: String?) -> Bool {
        said.append(([program] + arguments).joined(separator: " ") + (input.map { "\t" + $0 } ?? ""))
        return true
    }
}
