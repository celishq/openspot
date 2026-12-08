import Foundation

extension SpotRun {
    public var liveActs: [LiveRun] {
        live.filter(\.isAct)
    }

    func hold(_ process: ScriptProcess, of call: OpenCall) {
        let title = (try? spot.action(call.request.handler)).flatMap(\.title) ?? call.request.handler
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

    func stopLive() {
        live.forEach(stop)
    }

    private func release(_ run: LiveRun) {
        live.removeAll { $0 === run }
    }
}
