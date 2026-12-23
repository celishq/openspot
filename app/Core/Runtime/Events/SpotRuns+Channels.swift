import Foundation

extension SpotRuns {
    func deliver(_ message: ChannelMessage) -> Bool {
        if !schedule.isRead { schedule.read() }
        let takers = byID.values.filter { $0.spot.channels(in: settings).contains(message.channel) }
        let (allowed, waiting) = (takers.filter { mayRunAlone($0.spot.id) }, takers.filter { !mayRunAlone($0.spot.id) })
        heldAsks.formUnion(waiting.map(\.spot.id))
        askHeld()
        guard !allowed.isEmpty else { return false }
        for run in allowed where run.spot.triggers.runs(message.eventName, value: message.text) {
            run.trigger(message.message, key: "\(message.eventName) \(message.id)")
        }
        return true
    }
}
