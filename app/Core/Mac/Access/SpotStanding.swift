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
    public let lock: AccessLock
    let needs: Set<MacAccess>
    let maybe: Set<MacAccess>
    let last: [SpotUse: Date]

    init(_ spot: Spot, id: String? = nil, statuses: [MacAccess: AccessStatus], last: [String: Date], refused: [SpotUse: Date]?) {
        let ordered = { (set: Set<MacAccess>) in MacAccess.allCases.filter(set.contains) }
        needs = Set(spot.needs.filter { $0.action == nil }.map(\.access))
        let lock = AccessLock(spot, statuses: statuses, refused: refused ?? [:])
        self.lock = lock
        let every = spot.uses.reduce(Set<MacAccess>()) { $0.union($1.needs).union($1.mayNeed) }
        maybe = every.subtracting(needs)
        self.id = id ?? spot.id
        self.spot = spot
        uses = spot.uses.sorted { $0.rawValue < $1.rawValue }.map { UseNeeds(id: $0, needs: ordered($0.needs), maybe: ordered($0.mayNeed)) }
        accesses = MacAccess.allCases.filter(every.contains)
        let isRead = spot.needs.allSatisfy { statuses[$0.access] != nil }
        readiness = !isRead ? .unread : !lock.refused.isEmpty ? .review : !lock.own.isEmpty ? .access : refused == nil ? .unread : .ready
        var times: [SpotUse: Date] = [:]
        for (call, date) in last {
            guard let use = CommandLineCall.looseRule(of: call.split(separator: " ").map(String.init), spot: spot.id)?.rule.use else { continue }
            times[use] = max(times[use] ?? date, date)
        }
        self.last = times
    }

    public var fix: String? {
        readiness == .review && !spot.isAdded ? nil : readiness.fix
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
        readiness == .review ? "Tried \(lock.refused.map(\.rawValue).joined(separator: ", ")), which it doesn’t declare" : "Needs \(MacAccess.names(lock.own))"
    }

    public var banner: (title: String, line: String)? {
        switch readiness {
        case .review: ("\(title) needs permission", "It tried \(lock.refused.map(\.rawValue).joined(separator: ", ")), which it didn’t declare." + (spot.isAdded ? "" : " It comes with Openspot, so an update of Openspot fixes it."))
        case .access: ("\(title) needs permission", AccessGrant(spot, id: id, steps: lock.own, opens: nil).question + ".")
        case .ready, .unread: nil
        }
    }
}
