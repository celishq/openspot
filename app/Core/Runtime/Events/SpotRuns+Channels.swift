import Foundation

extension SpotRuns {
    func deliver(_ message: ChannelMessage) -> Task<Bool, Never>? {
        if !schedule.isRead { schedule.read() }
        let takers = byID.values.filter { $0.spot.channels(in: settings).contains(message.channel) }
        let (allowed, waiting) = (takers.filter { mayRunAlone($0.spot.id) }, takers.filter { !mayRunAlone($0.spot.id) })
        heldAsks.formUnion(waiting.map(\.spot.id))
        askHeld()
        guard !allowed.isEmpty else { return nil }
        let ends = allowed.filter { $0.spot.triggers.runs(message.eventName, value: message.text) }.map { run in
            let (ends, feed) = AsyncStream.makeStream(of: Bool.self)
            run.trigger(message.message, key: "\(message.eventName) \(message.id)") { end in
                if case .stopped = end { feed.yield(false) } else { feed.yield(true) }
                feed.finish()
            }
            return ends
        }
        return Task {
            var isTaken = true
            for end in ends {
                var isDone = false
                for await isEnded in end { isDone = isEnded }
                isTaken = isTaken && isDone
            }
            return isTaken
        }
    }
}
