import Foundation

extension SpotsModel {
    func readLocks(then next: (@MainActor () -> Void)? = nil) {
        let spots = entries.filter { $0.role == .card && $0.item == nil && !$0.spot.isBuiltIn }.map(\.spot)
        let api = runs.api
        lockRead?.cancel()
        lockRead = Task { [weak self] in
            let found = await Self.locks(of: spots, api: api)
            guard let self, !Task.isCancelled else { return }
            if found != locks { take(found) }
            next?()
        }
    }

    @concurrent
    private nonisolated static func locks(of spots: [Spot], api: CommandAPI?) async -> [String: AccessLock] {
        guard let api else { return [:] }
        let needed = Set(spots.flatMap(\.needs).map(\.access))
        let read = MacAccess.allCases.filter { ![.automation, .accessibility].contains($0) && (!$0.mayStartProcess || needed.contains($0)) }
        await api.system.read(read, from: api.mac, browsers: [])
        await api.system.readRefused(in: api)
        let facts = api.system.facts
        var statuses = facts.statuses
        if let accesses = api.mac.accesses { statuses[.accessibility] = await accesses.status(of: .accessibility) }
        let locks = spots.map { ($0.id, AccessLock($0, statuses: statuses, refused: facts.refused?[$0.id] ?? [:])) }
        return Dictionary(locks.filter { !$0.1.isEmpty }) { first, _ in first }
    }

    func unlock(_ id: String) {
        guard locks[id] != nil else { return }
        take(locks.filter { $0.key != id })
    }

    private func take(_ found: [String: AccessLock]) {
        guard isShown else {
            locks = found
            return
        }
        change(.fade) { locks = found }
    }

    public func waits(_ id: String) -> Bool {
        locks[id]?.waits == true
    }

    func isLocked(_ action: String, of id: String) -> Bool {
        locks[id]?.actions[action] != nil
    }

    func openWaiting(_ entry: Entry) -> Bool {
        if entry.item == nil, let main = entry.spot.mainCommand, isLocked(main, of: entry.spot.id) {
            grant(entry, for: main)
            return true
        }
        guard waits(entry.spot.id) else { return false }
        grant(entry)
        return true
    }
}
