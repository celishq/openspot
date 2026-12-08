import Foundation

extension SpotRun {
    public var pressStops: Bool {
        scriptMode.keepsState
    }

    public var liveActs: [LiveRun] {
        live.filter(\.isAct)
    }

    func hold(_ process: ScriptProcess, of call: OpenCall) {
        let handler = call.request.handler
        let title = (try? spot.action(handler)).flatMap(\.title) ?? (handler == ScriptEntry.press.name ? spot.name : handler)
        let run = LiveRun(title: title, call: call.made, process: process)
        live.append(run)
        process.onExit { [weak self] _ in
            Task { @MainActor in self?.release(run) }
        }
    }

    public func stop(_ run: LiveRun) {
        if calls.contains(where: { $0 === run.call }) { stop(run.call) }
        run.process.stop()
    }

    public func stop(liveRun id: UUID) {
        if let run = live.first(where: { $0.id == id }) { stop(run) }
    }

    func stopLive() {
        live.forEach(stop)
    }

    private func release(_ run: LiveRun) {
        live.removeAll { $0 === run }
    }
}
