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

    func named(_ words: [String], in folders: [String], limit: Int) -> [Hit] {
        asked.append(words)
        return isIndexing ? hits(found, in: folders) : []
    }

    func opened(withinDays days: Int, in folders: [String], limit: Int) -> [Hit] { isIndexing ? hits(recent, in: folders) : [] }

    func downloaded(in folders: [String], limit: Int) -> [Hit] { isIndexing ? hits(downloads, in: folders) : [] }
    func lastOpened(_ path: String) -> Date? { opens[path] }
    func isOn(for folder: String) -> Bool { isIndexing }

    private func hits(_ paths: [String], in folders: [String]) -> [Hit] {
        paths.filter { path in folders.contains { path.hasPrefix($0 + "/") } }.map(hit)
    }

    private func hit(_ path: String) -> Hit { Hit(path: path, opened: opens[path]) }
}

/// Programs that only say what they were asked, one line each, with their stdin after a tab.
final class FakePrograms: Programs {
    private(set) var said: [String] = []
    var picked = ""

    @discardableResult
    func run(_ program: String, _ arguments: [String], input: String?) -> Bool {
        said.append(([program] + arguments).joined(separator: " ") + (input.map { "\t" + $0 } ?? ""))
        return true
    }

    func output(of program: String, _ arguments: [String]) -> String {
        run(program, arguments, input: nil)
        return picked
    }
}
