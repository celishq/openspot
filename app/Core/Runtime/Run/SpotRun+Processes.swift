import Foundation

extension SpotRun {
    static let workerLimit = 16

    public var liveActs: [SpotProcess] {
        workers.filter(\.isAct)
    }

    var pressStops: Bool {
        scriptMode.keepsState
    }

    func startProcess(sending message: Message?, for call: Call?) -> SpotProcess? {
        let serves = message == nil
        guard serves || workers.count < Self.workerLimit else { return nil }
        let given = call?.request.variables ?? [:]
        let script = ScriptProcess(spot: spot, sending: message, limit: nil, stopPause: runs.stopPause, variables: runs.variables(of: spot, given: given), settings: runs.settings, base: runs.environment, clock: runs.clock)
        let handler = message?.handler ?? ""
        let title = (try? spot.action(handler)).flatMap(\.title) ?? (handler == ScriptEntry.press.name || serves ? spot.name : handler)
        let process = SpotProcess(spot: spot, script: script, title: title, first: call)
        script.channel = runs.callers.channel(for: process.caller)
        runs.usage.track(script, of: spot.id)
        let id = process.id
        script.onGroupEnd { [weak self] _ in
            Task { @MainActor in self?.release(id) }
        }
        if serves {
            if let old = server { workers.append(old) }
            server = process
        } else {
            workers.append(process)
        }
        return process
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
        return opened.first { $0.id == id } ?? (scriptMode.keepsState && server?.serves(id) == true ? opened.last : nil)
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
