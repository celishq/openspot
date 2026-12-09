import Foundation

extension SpotRun {
    func hold(_ process: ScriptProcess, of call: Call) {
        let handler = call.handler
        call.title = (try? spot.action(handler)).flatMap(\.title) ?? spot.name
        call.process = process
        live.append(call)
        if live.count > Self.liveLimit { stopProcess(of: live.removeFirst()) }
        onReport(.live)
        process.onExit { [weak self] _ in
            Task { @MainActor in self?.release(call) }
        }
    }

    public func stopProcess(of call: Call) {
        if calls.contains(where: { $0 === call }) { cancel(call) }
        call.process?.stop()
    }

    func stopLive() {
        live.forEach { stopProcess(of: $0) }
    }

    private func release(_ call: Call) {
        call.process = nil
        live.removeAll { $0 === call }
        drewFrame(call)
        onReport(.live)
    }
}
