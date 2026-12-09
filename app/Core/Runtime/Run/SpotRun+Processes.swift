import Foundation

extension SpotRun {
    public var processes: [SpotProcess] {
        (server.map { [$0] } ?? []) + workers
    }

    var serving: SpotProcess? {
        server?.isServing == true ? server : nil
    }

    func hold(_ process: SpotProcess) {
        guard server !== process, !workers.contains(where: { $0 === process }) else { return }
        workers.append(process)
        if workers.count > Self.processLimit { stop(workers.removeFirst()) }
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
        workers.removeAll { $0 === process }
        self.server = process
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
        workers.removeAll { $0 === process }
        if server === process { server = nil }
        showActs()
        onReport(.processes)
    }
}
