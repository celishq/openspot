import Foundation

public struct SpotStanding: Identifiable, Equatable, Sendable {
    public struct UseNeeds: Identifiable, Equatable, Sendable {
        public let id: SpotUse
        public let needs: [MacAccess]
        public let maybe: [MacAccess]

        public var needsLine: String? {
            let parts = [needs.isEmpty ? nil : "Needs \(MacAccess.names(needs))", maybe.isEmpty ? nil : "May ask for \(MacAccess.names(maybe))"].compactMap { $0 }
            return parts.isEmpty ? nil : parts.joined(separator: " · ")
        }
    }

    public let id: String
    public let spot: Spot
    public let readiness: SpotReadiness
    public let uses: [UseNeeds]
    public let accesses: [MacAccess]
    public let missing: [MacAccess]
    public let refused: [SpotUse]
    public let lockedActions: [String: [MacAccess]]
    let needs: Set<MacAccess>
    let maybe: Set<MacAccess>
    let last: [SpotUse: Date]

    init(_ spot: Spot, id: String? = nil, statuses: [MacAccess: AccessStatus], last: [String: Date], refused: [SpotUse: Date]?) {
        let ordered = { (set: Set<MacAccess>) in MacAccess.allCases.filter(set.contains) }
        needs = Self.own(spot)
        let actionNeeds = Self.byAction(spot)
        let every = spot.uses.reduce(Set<MacAccess>()) { $0.union($1.needs).union($1.mayNeed) }
        maybe = every.subtracting(needs)
        self.id = id ?? spot.id
        self.spot = spot
        uses = spot.uses.sorted { $0.rawValue < $1.rawValue }.map { UseNeeds(id: $0, needs: ordered($0.needs), maybe: ordered($0.mayNeed)) }
        accesses = MacAccess.allCases.filter(every.contains)
        let missing = Self.missing(needs, statuses: statuses)
        let undeclared = Self.undeclared(by: spot, refused: refused ?? [:])
        let isRead = actionNeeds.values.reduce(needs) { $0.union($1) }.allSatisfy { statuses[$0] != nil }
        readiness = !isRead ? .unread : !undeclared.isEmpty ? .review : !missing.isEmpty ? .access : refused == nil ? .unread : .ready
        self.missing = missing
        self.refused = undeclared
        lockedActions = actionNeeds.mapValues { Self.missing($0, statuses: statuses) }.filter { !$0.value.isEmpty }
        var times: [SpotUse: Date] = [:]
        for (call, date) in last {
            guard let use = CommandLineCall.looseRule(of: call.split(separator: " ").map(String.init), spot: spot.id)?.rule.use else { continue }
            times[use] = max(times[use] ?? date, date)
        }
        self.last = times
    }

    static func lacks(_ spot: Spot, statuses: [MacAccess: AccessStatus], refused: [SpotUse: Date]) -> Bool {
        !undeclared(by: spot, refused: refused).isEmpty || !missing(own(spot), statuses: statuses).isEmpty
    }

    static func locked(_ spot: Spot, statuses: [MacAccess: AccessStatus]) -> Set<String> {
        Set(byAction(spot).filter { !missing($0.value, statuses: statuses).isEmpty }.keys)
    }

    private static func own(_ spot: Spot) -> Set<MacAccess> {
        Set(spot.needs.filter { $0.action == nil }.map(\.access))
    }

    private static func byAction(_ spot: Spot) -> [String: Set<MacAccess>] {
        spot.needs.reduce(into: [:]) { found, need in
            if let action = need.action { found[action, default: []].insert(need.access) }
        }
    }

    private static func missing(_ needs: Set<MacAccess>, statuses: [MacAccess: AccessStatus]) -> [MacAccess] {
        MacAccess.allCases.filter { needs.contains($0) && [.denied, .unasked].contains(statuses[$0] ?? .unknown) }
    }

    private static func undeclared(by spot: Spot, refused: [SpotUse: Date]) -> [SpotUse] {
        SpotUse.allCases.filter { refused[$0] != nil && !spot.uses.contains($0) }
    }

    var byUse: [UseNeeds] {
        uses.filter { !$0.needs.isEmpty || !$0.maybe.isEmpty }
    }

    public var title: String {
        spot.name
    }

    public var detail: String {
        spot.subtitle ?? ""
    }

    public var lacks: Bool {
        readiness.lacks
    }

    public var lack: String {
        readiness == .review ? "Tried \(refused.map(\.rawValue).joined(separator: ", ")), which it doesn’t declare" : "Needs \(MacAccess.names(missing))"
    }

    public var banner: (title: String, line: String)? {
        switch readiness {
        case .review: ("\(title) needs your review", lack)
        case .access: ("\(title) can’t run yet", "It needs \(MacAccess.names(missing)) from macOS.")
        case .ready, .unread: nil
        }
    }
}
