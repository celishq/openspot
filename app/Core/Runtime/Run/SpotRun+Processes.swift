import Foundation

extension SpotRun {
    static let workerLimit = 16

    public var liveActs: [SpotProcess] {
        workers.filter(\.isAct)
    }

    func startProcess(sending message: Message, for call: Call) -> SpotProcess? {
        guard workers.count < Self.workerLimit else { return nil }
        let given = call.request.variables
        let script = ScriptProcess(spot: spot, sending: message, limit: nil, stopPause: runs.stopPause, variables: runs.variables(of: spot, given: given), settings: runs.settings, base: runs.environment, clock: runs.clock)
        let handler = message.handler
        let title = (try? spot.action(handler)).flatMap(\.title) ?? (handler == ScriptEntry.press.name ? spot.name : handler)
        let process = SpotProcess(spot: spot, script: script, title: title, first: call)
        script.channel = runs.callers.channel(for: process.caller)
        runs.usage.track(script, of: spot.id)
        let id = process.id
        script.onGroupEnd { [weak self] _ in
            Task { @MainActor in self?.release(id) }
        }
        workers.append(process)
        return process
    }

    func serve(by identity: SpotCaller, call: UUID?, send: @escaping @Sendable (String) -> Void) -> SpotServer? {
        guard server == nil, let process = workers.first(where: { $0.caller === identity }), process.first == call, opened.contains(where: { $0.id == process.first }) else { return nil }
        workers.removeAll { $0 === process }
        server = process
        let serving = SpotServer(send: send)
        process.serving = serving
        link.settle()
        return serving
    }

    func unserve(_ process: SpotProcess) {
        guard server === process, let serving = process.serving else { return }
        server = nil
        workers.append(process)
        for call in serving.end() { finish(call, .failed(SpotServer.unanswered)) }
        showActs()
    }

    public func stop(_ process: SpotProcess) {
        if let call = opened.first(where: { $0.id == process.first }) { cancel(call) }
        process.stop()
    }

    public func stop(process id: UUID) {
        guard let process = workers.first(where: { $0.id == id }) else { return }
        stop(process)
    }

    func call(_ id: UUID?) -> Call? {
        guard let id else { return nil }
        return opened.first { $0.id == id }
    }

    func stopProcess(of call: UUID) {
        (workers + (server.map { [$0] } ?? [])).first { $0.first == call }?.stop()
    }

    func stopProcesses() {
        server?.stop()
        workers.forEach { $0.stop() }
    }

    private func release(_ id: UUID) {
        workers.removeAll { $0.id == id }
        if server?.id == id { server = nil }
        showActs()
    }
}
