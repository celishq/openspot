import Foundation

extension SpotRuns {
    func serve(_ id: String, by caller: RunLink, calls: @escaping @Sendable (String) -> Void) async -> CommandAnswer {
        guard let run = byID[id], let process = caller.process, processes.contains(where: { $0 === process }) else {
            return CommandAnswer(errors: "`openspot calls` prints calls only in a run that Openspot started.\n", code: 2)
        }
        guard run.server == nil else {
            return CommandAnswer(errors: "\(run.spot.name) already serves its calls in another process.\n", code: 2)
        }
        let server = SpotServer(process: process, caller: caller, links: links, send: calls)
        run.server = server
        run.calls.filter { $0.process === process }.forEach { $0.hasServed = true }
        calls("\n")
        run.settleScript()
        await withTaskCancellationHandler {
            await server.over()
        } onCancel: {
            Task { @MainActor in server.end() }
        }
        if run.server === server { run.server = nil }
        return CommandAnswer()
    }
}
