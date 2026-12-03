import Foundation

extension SpotsModel {
    func readWaiting() {
        let spots = entries.filter { $0.role == .card && $0.item == nil && !$0.spot.isBuiltIn }.map(\.spot)
        let api = runs.api
        waitingRead?.cancel()
        waitingRead = Task { [weak self] in
            let found = await Self.waiting(spots, api: api)
            guard let self, !Task.isCancelled else { return }
            if found.waiting != waiting { waiting = found.waiting }
            if found.locked != lockedActions { lockedActions = found.locked }
        }
    }

    @concurrent
    private nonisolated static func waiting(_ spots: [Spot], api: CommandAPI?) async -> (waiting: Set<String>, locked: [String: Set<String>]) {
        guard let api else { return ([], [:]) }
        await api.system.read(MacAccess.allCases.filter { ![.automation, .accessibility].contains($0) }, from: api.mac, browsers: [])
        await api.system.readRefused(in: api)
        let facts = api.system.facts
        var statuses = facts.statuses
        if let accesses = api.mac.accesses { statuses[.accessibility] = await accesses.status(of: .accessibility) }
        let waiting = Set(spots.filter { spot in
            SpotStanding.lacks(spot, statuses: statuses, refused: facts.refused?[spot.id] ?? [:])
        }.map(\.id))
        let locked = Dictionary(spots.map { ($0.id, SpotStanding.locked($0, statuses: statuses)) }.filter { !$0.1.isEmpty }) { first, _ in first }
        return (waiting, locked)
    }

    func isLocked(_ action: String, of id: String) -> Bool {
        lockedActions[id]?.contains(action) == true
    }

    func openWaiting(_ entry: Entry) -> Bool {
        if entry.item == nil, let sole = entry.spot.soleCommand, isLocked(sole, of: entry.spot.id) {
            askAccess(of: entry, for: sole)
            return true
        }
        guard waiting.contains(entry.spot.id) else { return false }
        askAccess(of: entry)
        return true
    }
}
