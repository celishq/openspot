import Foundation

extension SpotRuns {
    func serve(_ id: String, by callLink: CallLink, peer: pid_t, calls: @escaping @Sendable (String) -> Void) async -> CommandAnswer {
        guard let run = byID[id], let process = run.workers.first(where: { $0.script === callLink.process }) else {
            return CommandAnswer(errors: "`openspot calls` prints calls only in a run that Openspot started.\n", code: 2)
        }
        guard !process.script.isDetached, !process.script.isStopped else {
            return CommandAnswer(errors: "Openspot stopped reading this run before its first word ended, so it serves no calls.\n", code: 2)
        }
        guard run.serving == nil else {
            return CommandAnswer(errors: "\(run.spot.name) already serves its calls in another process.\n", code: 2)
        }
        let server = SpotServer(callLink: callLink, links: links, send: calls)
        run.serve(by: process, server)
        let apart = peer > 0 ? getpgid(peer) : 0
        let guards = apart > 0 && apart != callLink.group?.id
        if guards { ProcessGroups.enter(apart) }
        defer { if guards { ProcessGroups.leave(apart) } }
        calls("\n")
        run.callRoute.onServe()
        run.callRoute.settle()
        await withTaskCancellationHandler {
            await server.over()
        } onCancel: {
            Task { @MainActor in server.end() }
        }
        return CommandAnswer()
    }
}
