import Foundation

public struct AccessLock: Equatable, Sendable {
    public let own: [MacAccess]
    public let actions: [String: [MacAccess]]
    public let refused: [SpotUse]

    init(_ spot: Spot, statuses: [MacAccess: AccessStatus], refused: [SpotUse: Date]) {
        let lacks = { (access: MacAccess) in [.denied, .unasked].contains(statuses[access] ?? .unknown) }
        own = spot.needs.filter { $0.action == nil && lacks($0.access) }.map(\.access)
        actions = spot.needs.reduce(into: [:]) { found, need in
            if let action = need.action, lacks(need.access) { found[action, default: []].append(need.access) }
        }
        self.refused = SpotUse.allCases.filter { refused[$0] != nil && !spot.uses.contains($0) }
    }

    public var waits: Bool {
        !own.isEmpty || !refused.isEmpty
    }

    var isEmpty: Bool {
        own.isEmpty && actions.isEmpty && refused.isEmpty
    }

    func steps(for action: String?) -> [MacAccess] {
        action.map { actions[$0] ?? [] } ?? own
    }

    var all: [MacAccess] {
        MacAccess.allCases.filter { access in own.contains(access) || actions.values.contains { $0.contains(access) } }
    }
}
