import Foundation

extension SpotRuns {
    func serve(_ id: String, by identity: SpotCaller, call: UUID?, send: @escaping @Sendable (String) -> Void) async -> CommandAnswer {
        guard let run = byID[id] else {
            return CommandAnswer(errors: "`openspot calls` runs only in a run of a spot, while its first call is open.\n", code: 2)
        }
        if let server = run.server, server.caller !== identity {
            return CommandAnswer(errors: "\(run.spot.name) has a server already, so this process answers its first call and ends.\n", code: 2)
        }
        guard let serving = run.serve(by: identity, call: call, send: send) else {
            return CommandAnswer(errors: "`openspot calls` runs only while the first call of its process is open, and once in that process.\n", code: 2)
        }
        await withTaskCancellationHandler {
            await serving.over()
        } onCancel: {
            Task { @MainActor [weak run] in
                guard let run, let server = run.server, server.serving === serving else { return }
                run.unserve(server)
            }
        }
        return CommandAnswer()
    }
}
