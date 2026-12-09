import Foundation
import os

extension SpotCheck {
    static let awayLimit: TimeInterval = 5

    @MainActor
    static func idleFault(of script: Spot, in runs: SpotRuns, limit: TimeInterval) async -> String? {
        guard !script.showsAtLaunch, let (server, process) = await served(script, ScriptEntry.show.name, in: runs, limit: limit) else { return nil }
        server.settle(isWanted: false)
        let hasExited = await exit(of: process, within: awayLimit, clock: runs.clock)
        process.stop()
        guard !hasExited else { return nil }
        return "\(script.name) serves its calls but is still running after \(EventName.panelAway), so its process stays alive while nothing shows it. Exit on that word once it has no work left."
    }

    @MainActor
    static func servesFromLaunch(_ script: Spot, in runs: SpotRuns, limit: TimeInterval) async -> Bool {
        guard script.showsAtLaunch, let (_, process) = await served(script, EventName.appLaunch, in: runs, limit: limit) else { return false }
        process.stop()
        return true
    }

    @MainActor
    private static func served(_ script: Spot, _ word: String, in runs: SpotRuns, limit: TimeInterval) async -> (SpotServer, ScriptProcess)? {
        guard case .process = FrameSource(script) else { return nil }
        let run = runs.run(for: script)
        let (stream, _, started) = runs.frames(of: script, Message(word, given: nil), limit: limit, reason: word, variables: [:], call: nil)
        guard let process = started else { return nil }
        Task {
            do { for try await _ in stream {} } catch {}
        }
        let isServing = await first(within: limit, clock: runs.clock) { done in
            run.onServe = { done(true) }
            process.onExit { _ in done(false) }
        }
        run.onServe = {}
        guard isServing, let server = run.server else {
            process.stop()
            return nil
        }
        return (server, process)
    }

    @MainActor
    private static func exit(of process: ScriptProcess, within limit: TimeInterval, clock: RunClock) async -> Bool {
        await first(within: limit, clock: clock) { done in process.onExit { _ in done(true) } }
    }

    @MainActor
    private static func first(within limit: TimeInterval, clock: RunClock, _ start: (@escaping @Sendable (Bool) -> Void) -> Void) async -> Bool {
        let waiting = OSAllocatedUnfairLock<CheckedContinuation<Bool, Never>?>(initialState: nil)
        let done: @Sendable (Bool) -> Void = { answer in
            waiting.withLock { held in
                defer { held = nil }
                return held
            }?.resume(returning: answer)
        }
        var timer: Task<Void, Never>?
        let answer = await withCheckedContinuation { continuation in
            waiting.withLock { $0 = continuation }
            start(done)
            timer = Task { @MainActor in
                try? await clock.sleep(.seconds(limit), nil)
                done(false)
            }
        }
        timer?.cancel()
        return answer
    }
}
