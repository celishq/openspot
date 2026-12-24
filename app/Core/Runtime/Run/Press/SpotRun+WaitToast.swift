import Foundation

extension SpotRun {
    static let waitToastPause: Duration = .seconds(3)

    func startWaitToast(of call: ScriptCall, for press: Press) {
        guard press.closes, let words = press.wait else { return }
        let id = ObjectIdentifier(call)
        waitToasts[id] = Task { [weak self, clock = runs.clock] in
            do { try await clock.sleep(Self.waitToastPause, Self.waitToastPause / 10) } catch { return }
            guard !Task.isCancelled, let self else { return }
            onReport(.toast(.work("\(words)…", id: toastID(of: id))))
        }
    }

    func endWaitToast(of call: ScriptCall) {
        endWaitToast(ObjectIdentifier(call))
    }

    func endWaitToasts() {
        waitToasts.keys.forEach(endWaitToast)
    }

    private func endWaitToast(_ id: ObjectIdentifier) {
        guard let wait = waitToasts.removeValue(forKey: id) else { return }
        wait.cancel()
        onReport(.dropToast(toastID(of: id)))
    }

    private func toastID(of id: ObjectIdentifier) -> String {
        "wait:\(id.hashValue)"
    }
}
