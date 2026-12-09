import Foundation

extension SpotRun {
    var serving: SpotProcess? {
        processes.first(where: \.isServing)
    }

    func hold(_ process: SpotProcess) {
        guard !processes.contains(where: { $0 === process }) else { return }
        processes.append(process)
        if processes.count > Self.processLimit { stop(processes.removeFirst()) }
        onReport(.processes)
        process.script.onExit { [weak self, weak process] _ in
            Task { @MainActor in
                guard let process else { return }
                self?.release(process)
            }
        }
    }

    func serve(by process: SpotProcess, _ server: SpotServer) {
        hold(process)
        process.server = server
        showActs()
    }

    public func stop(_ process: SpotProcess) {
        if let first = process.first, calls.contains(where: { $0 === first }) { cancel(first) }
        process.stop()
    }

    func cancelProcess(of call: Call.ID) {
        guard let process = processes.first(where: { $0.first?.id == call }) else { return }
        if process.isAct { process.script.detach() } else { process.stop() }
    }

    func stopProcesses() {
        processes.forEach(stop)
    }

    private func release(_ process: SpotProcess) {
        processes.removeAll { $0 === process }
        showActs()
        onReport(.processes)
    }
}
