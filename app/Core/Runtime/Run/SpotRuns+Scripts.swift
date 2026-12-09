import Foundation

extension SpotRuns {
    typealias Frames = (stream: AsyncThrowingStream<String, Error>, cancel: () -> Void, process: ScriptProcess?)

    func frames(of spot: Spot, _ message: Message, limit: TimeInterval?, reason: String?, variables: [String: String], call: Call?) -> Frames {
        switch FrameSource(spot) {
        case .host:
            let (sheet, id, base) = (spot.host, spot.id, environment)
            let (stream, cancel) = answered { [weak self] in
                guard let sheet else { return "" }
                let answer = try await sheet.answer([message.handler], input: message.text, base: base)
                for effect in answer.effects { await self?.take(effect, of: id, call: call) }
                return answer.frame
            }
            return (stream, cancel, nil)
        case .inline:
            let limit = self.limit(of: message.handler, given: limit)
            let inline = send(InlineCall(arguments: [message.handler], variables: self.variables(of: spot, given: variables), input: message.text, limit: limit, request: RunLink.Request(reason: reason)), to: spot)
            let (stream, cancel) = answered { [clock] in
                switch await inline.outcome(limit: limit, clock: clock) {
                case .frame(let text): return text
                case .failed(let error): throw error
                case .dropped: return ""
                }
            }
            return (stream, {
                inline.cancel()
                cancel()
            }, nil)
        default:
            return process(of: spot, message, limit: limit, reason: reason, variables: variables, call: call)
        }
    }

    func send(_ inline: InlineCall, to spot: Spot) -> InlineCall {
        script(of: spot).send(inline)
        return inline
    }

    func script(of spot: Spot) -> InlineScript {
        let stamp = stamps[spot.id]
        if let kept = loaded[spot.id], kept.stamp == stamp, !kept.script.hasEnded { return kept.script }
        loaded[spot.id]?.script.end()
        let id = spot.id
        let idle = max(inlineIdle, TimeInterval(spot.triggers.every ?? 0) * 1.5)
        let bound = Dictionary(spot.bindings.compactMap { binding in byID[binding.spot].map { (binding.name, $0.spot) } }) { first, _ in first }
        let env = SpotEnv(spot: spot, cache: cache, fetch: fetch, locale: api?.mac.locale() ?? .autoupdatingCurrent, runs: self, clock: clock)
        let script = InlineScript(spot: spot, api: api, links: links, limit: showLimit, idle: idle, bound: bound, base: environment, env: env) { [usage] seconds in
            usage.add(ProcessTime(cpu: seconds, wakeups: 0), to: id, at: usage.now())
        }
        loaded[id] = (stamp, script)
        return script
    }

    func dropScript(of id: String) {
        loaded.removeValue(forKey: id)?.script.end()
    }
}
