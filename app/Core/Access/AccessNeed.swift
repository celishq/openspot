import Foundation

public struct AccessNeed: Hashable, Sendable {
    public let access: MacAccess
    public let action: String?
    public let why: String?

    static func list(own: Set<SpotUse>, actions: [String: Set<SpotUse>], descriptions: [SpotUse: String]) -> [AccessNeed] {
        let reason = { (uses: Set<SpotUse>, access: MacAccess) in
            uses.filter { $0.needs.contains(access) }.sorted { $0.rawValue < $1.rawValue }.lazy.compactMap { descriptions[$0] }.first
        }
        let mine = MacAccess.allCases.filter { access in own.contains { $0.needs.contains(access) } }
        let theirs = actions.keys.sorted().flatMap { action in
            MacAccess.allCases.filter { access in !mine.contains(access) && actions[action, default: []].contains { $0.needs.contains(access) } }
                .map { AccessNeed(access: $0, action: action, why: reason(actions[action, default: []], $0)) }
        }
        return mine.map { AccessNeed(access: $0, action: nil, why: reason(own, $0)) } + theirs
    }
}
