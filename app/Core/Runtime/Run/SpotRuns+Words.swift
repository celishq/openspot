import Foundation

extension SpotRuns {
    func serve(_ id: String, by caller: SpotCaller, words: @escaping @Sendable (String) -> Void) async -> CommandAnswer {
        guard let run = byID[id], let process = caller.process, processes.contains(where: { $0 === process }) else {
            return CommandAnswer(errors: "`openspot words` prints words only in a run that Openspot started.\n", code: 2)
        }
        guard run.server == nil else {
            return CommandAnswer(errors: "\(run.spot.name) already serves its words in another process.\n", code: 2)
        }
        let server = SpotServer(process: process, caller: caller, send: words)
        run.server = server
        await withTaskCancellationHandler {
            await server.over()
        } onCancel: {
            Task { @MainActor in server.end() }
        }
        if run.server === server { run.server = nil }
        return CommandAnswer()
    }
}
