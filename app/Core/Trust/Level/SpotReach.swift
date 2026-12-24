import Foundation

public struct SpotReach: Equatable, Sendable {
    static let readingUses = Set(SpotUse.allCases.filter { $0.row == .reads })
    static let sendingUses = Set(SpotUse.allCases.filter { $0.row == .sends })
    static let fullCalls: Set<String> = ["state backup", "state restore", "update install"]

    public let folders: [String]
    public let readUses: Set<SpotUse>
    public let sends: SiteReach
    public let isFull: Bool
    let readsTimelines: Bool
    let network: SiteReach
    private(set) var readsChannels: Bool
    private var isJoined = false
    let opensLinks: Bool
    private let way: Way

    enum Way: Sendable {
        case network, types, links
    }

    init(folders: [String], readUses: Set<SpotUse>, sends: SiteReach, isFull: Bool, readsTimelines: Bool, network: SiteReach, readsChannels: Bool, opensLinks: Bool, way: Way) {
        self.folders = folders
        self.readUses = readUses
        self.sends = sends
        self.isFull = isFull
        self.readsTimelines = readsTimelines
        self.network = network
        self.readsChannels = readsChannels
        self.opensLinks = opensLinks
        self.way = way
    }

    init(spot: Spot, settings: [String: [String: String]] = [:], drawsUnchecked: Bool = false) {
        let uses = spot.uses
        let network = spot.sites(of: .network)
        let server = spot.remoteSpot.map { SiteReach.sites([$0.host]) } ?? .nowhere
        let reached = network.joined(with: server)
        let links = spot.sites(of: .open)
        let sends = uses.contains(.paste) ? .anySite : reached.joined(with: links)
        let calls = spot.listed[.app]
        let isFullCall = uses.contains(.app) && (calls.map { !Self.fullCalls.isDisjoint(with: $0.keys) } ?? true)
        self.init(
            folders: spot.folders(in: settings) ?? [],
            readUses: uses.intersection(Self.readingUses).subtracting(spot.handsClipboard ? [.clipboardRead] : []),
            sends: sends,
            isFull: uses.contains(.fullAccess) || isFullCall || (drawsUnchecked && !spot.isBuiltIn && !spot.views.isEmpty),
            readsTimelines: uses.isSuperset(of: [.timeline, TimelineCall.othersUse]),
            network: network,
            readsChannels: spot.takesChannels,
            opensLinks: spot.listed[.open] == nil,
            way: reached != .nowhere ? .network : uses.contains(.paste) && links == .nowhere ? .types : links != .nowhere && !uses.contains(.paste) ? .links : .network
        )
    }

    init(binding spot: Spot) {
        self.init(spot: spot)
        if spot.isChannelInbox { readsChannels = false }
        isJoined = !spot.isBuiltIn
    }

    init(joining reaches: [SpotReach]) {
        self.init(
            folders: reaches.flatMap(\.folders).reduce(into: []) { kept, folder in if !kept.contains(folder) { kept.append(folder) } },
            readUses: reaches.reduce(into: Set()) { $0.formUnion($1.readUses) },
            sends: reaches.reduce(.nowhere) { $0.joined(with: $1.sends) },
            isFull: reaches.contains(where: \.isFull),
            readsTimelines: reaches.contains(where: \.readsTimelines),
            network: reaches.reduce(.nowhere) { $0.joined(with: $1.network) },
            readsChannels: reaches.contains(where: \.readsChannels),
            opensLinks: reaches.contains(where: \.opensLinks),
            way: Set(reaches.filter { $0.sends != .nowhere }.map(\.way)).count == 1 ? reaches.first { $0.sends != .nowhere }?.way ?? .network : .network
        )
    }

    public var reads: Bool {
        !folders.isEmpty || !readUses.isEmpty || readsTimelines || readsChannels
    }

    public var level: SpotLevel {
        if isFull { return .fullAccess }
        guard reads else { return .seesWhatYouGive }
        return sends == .nowhere ? .staysOnYourMac : .sharesYourData
    }

    public func line(runsByItself: Bool) -> String {
        let when = runsByItself ? "also when you aren't using it" : "only when you use it"
        return switch level {
        case .seesWhatYouGive where sends == .nowhere || way == .links && sends == .anySite: "Sees only what you give it" + (opensLinks ? ", and can open links." : ".")
        case .seesWhatYouGive: "Sees only what you give it. It can \(sending("that"))" + (opensLinks ? ", and open links." : ".")
        case .staysOnYourMac: "Can read \(Self.listed(read)), \(when). It can't send what it reads."
        case .sharesYourData: "Can read \(Self.listed(read)) and \(sending("what it reads")), \(when)."
        case .fullAccess: "Full access. It can do everything you can. Install it only if you trust the developer."
        }
    }

    private func sending(_ data: String) -> String {
        if way == .types { return "type \(data) into other apps" }
        if way == .links { return "open links" + (sendSites.map { " to \(Self.listed($0))" } ?? "") + ", which can carry \(data)" }
        return "send \(data) " + (sendSites.map { "to \(Self.listed($0))" } ?? "over the internet")
    }

    public var isUnlisted: Bool {
        reads && network == .anySite && !isFull
    }

    func joins(_ other: SpotReach) -> Bool {
        let leaks = (reads || other.reads) && (canSend || other.canSend)
        return !leaks || covers(other) || other.covers(self)
    }

    private var canSend: Bool {
        sends != .nowhere || isJoined && !reads
    }

    func covers(_ other: SpotReach) -> Bool {
        if isFull { return true }
        if other.isFull { return false }
        guard other.readUses.isSubset(of: readUses), !other.readsTimelines || readsTimelines, !other.readsChannels || readsChannels, other.folders.allSatisfy(holds) else { return false }
        return sends.covers(other.sends) && (sends == .anySite || !other.canSend || other.sends != .nowhere)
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
