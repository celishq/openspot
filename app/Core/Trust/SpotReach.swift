import Foundation

public struct SpotReach: Equatable, Sendable {
    public enum Sends: Equatable, Sendable {
        case nowhere
        case sites(Set<String>)
        case anywhere
    }

    static let readingUses = Set(SpotUse.allCases.filter { $0.row == .reads })
    static let sendingUses = Set(SpotUse.allCases.filter { $0.row == .sends })
    static let fullCalls: Set<String> = ["state backup", "state restore", "update install"]

    public let folders: [String]
    public let readUses: Set<SpotUse>
    public let sends: Sends
    public let isFull: Bool
    let readsTimelines: Bool
    let reachesAnySite: Bool
    var readsChannels = false
    var sharesChannels = false
    var sites: [String]?

    init(folders: [String], readUses: Set<SpotUse>, sends: Sends, isFull: Bool, readsTimelines: Bool = false, reachesAnySite: Bool = false) {
        self.folders = folders
        self.readUses = readUses
        self.sends = sends
        self.isFull = isFull
        self.readsTimelines = readsTimelines
        self.reachesAnySite = reachesAnySite
    }

    init(spot: Spot, settings: [String: [String: String]] = [:], drawsUnchecked: Bool = false) {
        let uses = spot.uses
        var sends = Sends.nowhere
        if let host = spot.remoteSpot?.host { sends = .sites([host]) }
        if uses.contains(.network) { sends = spot.listed[.network].map { .sites(Set($0.keys).union(spot.remoteSpot.map { [$0.host] } ?? [])) } ?? .anywhere }
        if uses.contains(.browser) { sends = Self.joined(sends, spot.listed[.browser].map { .sites(Set($0.keys)) } ?? .anywhere) }
        if uses.contains(.paste) { sends = .anywhere }
        let calls = spot.listed[.app]
        let isFullCall = uses.contains(.app) && (calls.map { !Self.fullCalls.isDisjoint(with: $0.keys) } ?? true)
        self.init(
            folders: spot.folders(in: settings) ?? [],
            readUses: uses.intersection(Self.readingUses),
            sends: sends,
            isFull: uses.contains(.fullAccess) || isFullCall || (drawsUnchecked && !spot.isBuiltIn && !spot.views.isEmpty),
            readsTimelines: uses.isSuperset(of: [.timeline, TimelineCall.othersUse]),
            reachesAnySite: uses.contains(.network) && spot.listed[.network] == nil
        )
        sites = spot.listed[.network].map { $0.keys.sorted() }
        readsChannels = spot.takesChannels
        sharesChannels = spot.takesChannels && !spot.isCore
    }

    init(joining reaches: [SpotReach]) {
        let sends = reaches.reduce(Sends.nowhere) { Self.joined($0, $1.sends) }
        self.init(folders: reaches.flatMap(\.folders).reduce(into: []) { kept, folder in if !kept.contains(folder) { kept.append(folder) } }, readUses: reaches.reduce(into: Set()) { $0.formUnion($1.readUses) }, sends: sends, isFull: reaches.contains(where: \.isFull), readsTimelines: reaches.contains(where: \.readsTimelines), reachesAnySite: reaches.contains(where: \.reachesAnySite))
        readsChannels = reaches.contains(where: \.readsChannels)
        sharesChannels = reaches.contains(where: \.sharesChannels)
    }

    private static func joined(_ one: Sends, _ other: Sends) -> Sends {
        switch (one, other) {
        case (.anywhere, _), (_, .anywhere): .anywhere
        case (.sites(let a), .sites(let b)): .sites(a.union(b))
        case (.nowhere, let sends), (let sends, .nowhere): sends
        }
    }

    public var reads: Bool {
        readsThings || readsChannels
    }

    private var readsThings: Bool {
        !folders.isEmpty || !readUses.isEmpty || readsTimelines
    }

    private var givesAway: Bool {
        readsThings || sharesChannels
    }

    public var level: SpotLevel {
        if isFull { return .fullAccess }
        switch (reads, sends != .nowhere) {
        case (_, false): return .staysOnYourMac
        case (false, true): return .sendsWhatYouGive
        case (true, true): return .sharesYourData
        }
    }

    public func line(runsByItself: Bool) -> String {
        let when = runsByItself ? "also when you aren't using it" : "only when you use it"
        let sites = sendSites.map(Self.listed) ?? "any site"
        return switch level {
        case .staysOnYourMac: reads ? "Stays on your Mac. It reads \(Self.listed(read)), \(when)." : "Stays on your Mac. It gets only what you give it."
        case .sendsWhatYouGive: "Sends only what you give it, to \(sites). It can't read your files."
        case .sharesYourData: "Shares your data. It reads \(Self.listed(read)) and sends what it reads to \(sites), \(when)."
        case .fullAccess: "Full access. It can do everything you can. Install it only if you trust the developer."
        }
    }

    public var isUnlisted: Bool {
        reads && reachesAnySite && !isFull
    }

    func joins(_ other: SpotReach) -> Bool {
        let leaks = (givesAway || other.givesAway) && (sends != .nowhere || other.sends != .nowhere)
        return !leaks || covers(other) || other.covers(self)
    }

    func covers(_ other: SpotReach) -> Bool {
        if isFull { return true }
        if other.isFull { return false }
        guard other.readUses.isSubset(of: readUses), !other.readsTimelines || readsTimelines, !other.sharesChannels || sharesChannels, other.folders.allSatisfy(holds) else { return false }
        switch (other.sends, sends) {
        case (.nowhere, _), (_, .anywhere): return true
        case (.sites(let theirs), .sites(let mine)): return theirs.isSubset(of: mine)
        default: return false
        }
    }

    private func holds(_ folder: String) -> Bool {
        folders.contains { mine in
            mine == Sandbox.home || folder == mine || folder.hasPrefix(mine.hasSuffix("/") ? mine : mine + "/")
        }
    }

    private var sendSites: [String]? {
        if case .sites(let sites) = sends { return sites.sorted() }
        return nil
    }

    private var read: [String] {
        folders.map(Self.words(of:))
            + Self.readingUses.filter(readUses.contains).sorted { $0.rawValue < $1.rawValue }.map { $0.object ?? $0.rawValue }
            + (readsTimelines ? ["the timelines of your other spots"] : [])
            + (readsChannels ? ["the messages of the channels you pick"] : [])
    }

    static func words(of folder: String) -> String {
        folder == Sandbox.home ? "your home folder" : (folder as NSString).abbreviatingWithTildeInPath
    }

    private static func listed(_ words: [String]) -> String {
        guard words.count > 1 else { return words.first ?? "" }
        return words.dropLast().joined(separator: ", ") + " and " + (words.last ?? "")
    }
}
