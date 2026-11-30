import Foundation

extension SpotsModel {
    func readWaiting() {
        let spots = entries.filter { $0.role == .card && $0.item == nil && !$0.spot.isBuiltIn }.map(\.spot)
        let (api, runs) = (runs.api, runs)
        waitingRead?.cancel()
        waitingRead = Task { [weak self] in
            let found = await Self.waiting(spots, api: api, runs: runs)
            guard let self, !Task.isCancelled, found != waiting else { return }
            waiting = found
        }
    }

    @concurrent
    private nonisolated static func waiting(_ spots: [Spot], api: CommandAPI?, runs: SpotRuns) async -> Set<String> {
        guard let api else { return [] }
        await api.system.read(MacAccess.allCases.filter { ![.automation, .accessibility].contains($0) }, from: api.mac, browsers: [])
        await api.system.readRefused(in: api)
        let (facts, last) = (api.system.facts, runs.usage.lastUses)
        var statuses = facts.statuses
        if let accesses = api.mac.accesses { statuses[.accessibility] = await accesses.status(of: .accessibility) }
        return Set(spots.filter { spot in
            SpotStanding.lacks(spot, written: KeptCalls.shared.read(spot), statuses: statuses, last: last[spot.id] ?? [:], refused: facts.refused?[spot.id] ?? [:])
        }.map(\.id))
    }

    func openWaiting(_ id: String) -> Bool {
        guard waiting.contains(id) else { return false }
        openSettings(at: .spotOf(id))
        return true
    }
}
