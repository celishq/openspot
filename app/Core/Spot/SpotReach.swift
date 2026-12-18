import Foundation

public struct SpotReach: Equatable, Sendable {
    public enum Sends: Equatable, Sendable {
        case nowhere
        case sites(Set<String>)
        case anywhere
    }

    static let readingUses: Set<SpotUse> = [.clipboardRead, .screen, .context, .calendar, .reminders, .windows]
    static let fullCalls: Set<String> = ["state backup", "state restore", "update install"]

    public let folders: [String]
    public let readUses: Set<SpotUse>
    public let sends: Sends
    public let isFull: Bool
    let reachesAnySite: Bool

    init(folders: [String], readUses: Set<SpotUse>, sends: Sends, isFull: Bool, reachesAnySite: Bool = false) {
        self.folders = folders
        self.readUses = readUses
        self.sends = sends
        self.isFull = isFull
        self.reachesAnySite = reachesAnySite
    }

    init(spot: Spot, drawsUnchecked: Bool = false) {
        let uses = spot.uses
        var sends = Sends.nowhere
        if let host = spot.remoteSpot?.host { sends = .sites([host]) }
        if uses.contains(.network) { sends = spot.sites.map { .sites(Set($0.keys).union(spot.remoteSpot.map { [$0.host] } ?? [])) } ?? .anywhere }
        if uses.contains(.browser) || uses.contains(.paste) { sends = .anywhere }
        let calls = spot.appCalls
        let isFullCall = uses.contains(.app) && (calls.map { !Self.fullCalls.isDisjoint(with: $0.keys) } ?? true)
        self.init(
            folders: spot.writes(in: [:]) ?? [],
            readUses: uses.intersection(Self.readingUses),
            sends: sends,
            isFull: uses.contains(.fullAccess) || isFullCall || (drawsUnchecked && !spot.isBuiltIn && !spot.views.isEmpty),
            reachesAnySite: uses.contains(.network) && spot.sites == nil
        )
    }

    init(joining reaches: [SpotReach]) {
        let sends: Sends = reaches.reduce(.nowhere) { all, one in
            switch (all, one.sends) {
            case (.anywhere, _), (_, .anywhere): .anywhere
            case (.sites(let a), .sites(let b)): .sites(a.union(b))
            case (.nowhere, let other), (let other, .nowhere): other
            }
        }
        self.init(folders: Array(Set(reaches.flatMap(\.folders))).sorted(), readUses: reaches.reduce(into: Set()) { $0.formUnion($1.readUses) }, sends: sends, isFull: reaches.contains(where: \.isFull), reachesAnySite: reaches.contains(where: \.reachesAnySite))
    }

    public var reads: Bool {
        !folders.isEmpty || !readUses.isEmpty
    }

    public var level: SpotLevel {
        if isFull { return .fullAccess }
        switch (reads, sends != .nowhere) {
        case (false, false): return .keepsToItself
        case (true, false): return .reads
        case (false, true): return .sends
        case (true, true): return .readsAndSends
        }
    }

    public var line: String {
        switch level {
        case .keepsToItself: "Keeps to itself. It can't read your files or reach the internet, and gets only what you give it."
        case .reads: "Reads \(Self.listed(read)). It has no way to send anything."
        case .sends: (sites.map { "Sends only to \(Self.listed($0))." } ?? "Can reach the internet.") + " It can't read your files, and gets only what you give it."
        case .readsAndSends: "Reads \(Self.listed(read)) and sends to \(sites.map(Self.listed) ?? "any site")."
        case .fullAccess: "Can do everything you can. Use it only if you trust its author."
        }
    }

    public var isUnlisted: Bool {
        reads && reachesAnySite && !isFull
    }

    func joins(_ other: SpotReach) -> Bool {
        let leaks = (reads || other.reads) && (sends != .nowhere || other.sends != .nowhere)
        return !leaks || covers(other) || other.covers(self)
    }

    func covers(_ other: SpotReach) -> Bool {
        if isFull { return true }
        if other.isFull { return false }
        guard other.readUses.isSubset(of: readUses), other.folders.allSatisfy(holds) else { return false }
        switch (other.sends, sends) {
        case (.nowhere, _), (_, .anywhere): return true
        case (.sites(let theirs), .sites(let mine)): return theirs.isSubset(of: mine)
        default: return false
        }
    }

    private func holds(_ folder: String) -> Bool {
        folders.contains { mine in
            mine == Sandbox.anywhere || folder == mine || folder.hasPrefix(mine.hasSuffix("/") ? mine : mine + "/")
        }
    }

    private var sites: [String]? {
        if case .sites(let sites) = sends { return sites.sorted() }
        return nil
    }

    private var read: [String] {
        folders.map { $0 == Sandbox.anywhere ? "your home folder" : ($0 as NSString).abbreviatingWithTildeInPath }
            + Self.readingUses.filter(readUses.contains).sorted { $0.rawValue < $1.rawValue }.map(Self.noun)
    }

    private static func noun(_ use: SpotUse) -> String {
        switch use {
        case .clipboardRead: "your clipboard"
        case .screen: "your screen"
        case .context: "what you're working on"
        case .calendar: "your calendars"
        case .reminders: "your reminders"
        case .windows: "your windows"
        default: use.rawValue
        }
    }

    private static func listed(_ words: [String]) -> String {
        guard words.count > 1 else { return words.first ?? "" }
        return words.dropLast().joined(separator: ", ") + " and " + (words.last ?? "")
    }
}
