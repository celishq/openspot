import Foundation

extension SpotRuns {
    func run(_ run: BoundRun, from caller: SpotCaller, app: (any RunningApp)?) async -> RunEnd {
        let spot = caller.spot
        let binding = run.binding
        let name = run.action
        guard let spotRun = byID[binding.spot] else {
            return .failed(.fault("\(spot.name) binds \(binding.name) to the spot \(binding.spot), which is not installed. Install \(binding.spot), or remove \(binding.name) from the [bindings] of its spot.toml."))
        }
        let bound = spotRun.spot
        if let refusal = join(of: spot, and: bound) { return .refused(refusal) }
        let action: Manifest.Action
        let pipe: CallPipe?
        do {
            action = try bound.action(name)
            try action.check.refuse(unknown: run.inputs.map(\.key) + (run.stdin.map { [$0] } ?? []))
            pipe = try run.pipe(for: action)
        } catch {
            return .refused(Self.reason(error))
        }
        if let out = run.out, !action.outputs.contains(where: { $0.name == out }) {
            return .refused("\(name) has no output \(out). Its outputs are: \(action.outputs.map(\.name).joined(separator: ", ")).")
        }
        let call = caller.request
        let chain = (call?.chain ?? []) + [spot.id]
        let links = (chain + [binding.spot]).joined(separator: " → ")
        if chain.contains(binding.spot) {
            return .refused("\(run.name) would run \(binding.spot) again in the chain \(links), so Openspot did not run it.")
        }
        if chain.count > Self.chainLimit {
            return .refused("\(run.name) would make the chain \(links) deeper than \(Self.chainLimit) runs, so Openspot did not run it.")
        }
        let limit = caller.limit
        limit?.hold()
        runWaits[spot.id, default: 0] += 1
        if runWaits[spot.id] == 1 { byID[spot.id]?.link.holdLimit() }
        defer {
            limit?.release()
            let left = (runWaits[spot.id] ?? 1) - 1
            runWaits[spot.id] = left > 0 ? left : nil
            if left <= 0 { byID[spot.id]?.link.releaseLimit() }
        }
        let inputs: [TextBlock.Field]
        do {
            inputs = try action.check.checked(await run.given(for: action))
        } catch {
            return .refused(Self.reason(error))
        }
        let frame: Frame?
        do {
            frame = try await spotRun.answer(to: Message(name, inputs: inputs), key: "run:\(UUID().uuidString)", chain: chain, isPressed: call?.isByPerson ?? false, pipe: pipe)
        } catch {
            return .failed(error as? SpotError ?? .fault(Self.reason(error)))
        }
        guard let frame else { return .unanswered("\(run.name) stopped before it answered.") }
        if frame.isOut { return pipe?.output == nil ? .values(frame.outputs) : .piped(frame.outputs) }
        if frame.isPicture {
            guard call?.isByPerson == true else {
                let handler = call?.handler ?? "a handler"
                return .refused("\(run.name) answers with a view, which needs the person, and \(spot.name) runs \(handler) with no press. Send a notification or open a float instead.")
            }
            guard let app else { return .failed(.fault("\(run.name) answers with a view, and no app shows it.")) }
            return await push(frame, of: spotRun, for: action, from: spot, app: app)
        }
        guard action.valueOutputs.isEmpty else { return .unanswered("\(run.name) answered with no values.") }
        return pipe?.output == nil ? .values([]) : .piped([])
    }

    private func push(_ frame: Frame, of run: SpotRun, for action: Manifest.Action, from spot: Spot, app: any RunningApp) async -> RunEnd {
        let id = run.spot.id
        let turn = pushed.hold(id, action: action, route: run.route, for: spot.id)
        await run.take(held: frame)
        let end = await withCheckedContinuation { waiting in
            pushed.wait(for: id, turn: turn, waiting)
            Task { [weak self] in
                guard self?.pushed[id]?.turn == turn else { return }
                if await !app.ask(id, from: spot.id, title: frame.root?.value(RootKey.title)) { self?.pushed.end(id, turn: turn, .failed(.fault("Openspot cannot show \(run.spot.name)."))) }
            }
        }
        if end != .cancelled, pushed[id] == nil { _ = await app.leave(id) }
        return end
    }

    static let chainLimit = 4

    func join(of spot: Spot, and other: Spot) -> String? {
        guard !SpotReach(binding: spot).joins(SpotReach(binding: other)) else { return nil }
        if !schedule.isRead { schedule.read() }
        let key = SpotSchedule.key(joining: spot.id, and: other.id)
        guard !schedule.isAllowed(key) else { return nil }
        if joinAsks.insert(key).inserted { onJoin(spot, other) }
        return "\(spot.name) and \(other.name) wait for you to let them work together, since together they can read your data and send it."
    }

    func allowJoin(of one: String, and other: String) {
        if !schedule.isRead { schedule.read() }
        schedule.allow(SpotSchedule.key(joining: one, and: other), at: clock.now())
        schedule.write()
    }

    func waitsInRun(_ id: String) -> Bool {
        runWaits[id] != nil
    }

    func answerPushed(_ lines: Frame, from id: String) {
        pushed.answer(lines, from: id)
    }

    func settlePushed(of id: String) {
        guard pushed.isWaiting(for: id), let run = byID[id], !run.showsSheet, run.calls.allSatisfy(\.isStopped) else { return }
        pushed.end(id, .cancelled)
    }

    func emit(_ event: String, values: [TextBlock.Field], from spot: Spot, by caller: SpotCaller?) {
        let request = caller?.request
        let isByPerson = request?.isByPerson ?? false
        let chain = (request?.chain ?? []) + [spot.id]
        let source = OwnedSheet.owner(of: spot.id) == nil ? spot.id : editor?.id
        for run in byID.values where OwnedSheet.owner(of: run.spot.id) == nil || run.isInView {
            for binding in run.spot.bindings where binding.spot == source {
                let heard = Manifest.BoundEvent(binding: binding.name, event: event)
                if run.spot.triggers.bindings.contains(heard), join(of: spot, and: run.spot) == nil { run.trigger(Message(heard.key, inputs: values), key: "\(Manifest.Triggers.table).\(heard.key)", isPressed: isByPerson, chain: chain) }
            }
        }
    }

    nonisolated static func reason(_ error: Error) -> String {
        (error as? SpotError)?.reason ?? error.localizedDescription
    }
}
