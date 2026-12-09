import Foundation

extension SpotRuns {
    func serve(_ id: String, by runLink: RunLink, peer: pid_t, calls: @escaping @Sendable (String) -> Void) async -> CommandAnswer {
        guard let run = byID[id], let process = runLink.process, processes.contains(where: { $0 === process }) else {
            return CommandAnswer(errors: "`openspot calls` prints calls only in a run that Openspot started.\n", code: 2)
        }
        guard !process.isDetached, !process.isStopped else {
            return CommandAnswer(errors: "Openspot stopped reading this run before its first word ended, so it serves no calls.\n", code: 2)
        }
        guard run.callRoute.server?.isOver != false else {
            return CommandAnswer(errors: "\(run.spot.name) already serves its calls in another process.\n", code: 2)
        }
        let server = SpotServer(process: process, runLink: runLink, links: links, send: calls)
        run.callRoute.server = server
        run.live.filter { $0.process === process }.forEach {
            $0.hasServed = true
            run.drewFrame($0)
        }
        let apart = peer > 0 ? getpgid(peer) : 0
        let guards = apart > 0 && apart != runLink.group?.id
        if guards { sentry?.keep(apart) }
        defer { if guards { sentry?.drop(apart) } }
        calls("\n")
        run.settleScript()
        await withTaskCancellationHandler {
            await server.over()
        } onCancel: {
            Task { @MainActor in server.end() }
        }
        if run.callRoute.server === server { run.callRoute.server = nil }
        return CommandAnswer()
    }
}
