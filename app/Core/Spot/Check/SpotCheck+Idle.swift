import Foundation
import os

extension SpotCheck {
    static let awayLimit: TimeInterval = 5
    static let servingMarks = ["openspot_calls", "openspot calls", "Openspot.calls"]
    static let sourceKinds: Set<String> = ["js", "sh", "swift"]

    @MainActor
    static func idleFault(of script: Spot, in runs: SpotRuns, limit: TimeInterval) async -> String? {
        guard !script.showsAtLaunch, let word = idleWord(of: script), let (server, process) = await served(script, word, in: runs, limit: limit) else { return nil }
        server.settle(isWanted: false)
        let hasExited = await exit(of: process, within: awayLimit, clock: runs.clock)
        server.end()
        process.stop()
        guard !hasExited else { return nil }
        return "\(script.name) serves its calls but is still running after \(EventName.panelAway), so its process stays alive while nothing shows it. Exit on that word once it has no work left."
    }

    static func idleNote(of script: Spot) -> String? {
        guard !script.hasSheet, !script.showsAtLaunch, idleWord(of: script) == nil, serves(script) else { return nil }
        return "\(script.id): it serves its calls, but has no sheet and hears no word that only reads, so openspot check cannot see whether it exits on \(EventName.panelAway). Make sure it does."
    }

    static func idleWord(of script: Spot) -> Message? {
        if script.hasSheet { return ScriptEntry.show.message() }
        if script.triggers.search { return ScriptEntry.search.message(["a"]) }
        return script.triggers.fills.keys.sorted().first.map { ScriptEntry.event(Manifest.Triggers.cache + "." + $0).message() }
    }

    @MainActor
    static func servesFromLaunch(_ script: Spot, in runs: SpotRuns, limit: TimeInterval) async -> Bool {
        guard script.showsAtLaunch, let (server, process) = await served(script, Message(EventName.appLaunch), in: runs, limit: limit) else { return false }
        server.end()
        process.stop()
        return true
    }

    @MainActor
    private static func served(_ script: Spot, _ word: Message, in runs: SpotRuns, limit: TimeInterval) async -> (SpotServer, ScriptProcess)? {
        guard case .process = FrameSource(script) else { return nil }
        let run = runs.run(for: script)
        let (stream, _, started) = runs.frames(of: script, word, limit: limit, reason: word.handler, variables: [:], call: nil)
        guard let process = started else { return nil }
        Task {
            do { for try await _ in stream {} } catch {}
        }
        let isServing = await first(within: limit, clock: runs.clock) { done in
            run.callRoute.onServe = { done(true) }
            process.onExit { _ in done(false) }
        }
        run.callRoute.onServe = {}
        guard isServing, let server = run.callRoute.server else {
            process.stop()
            return nil
        }
        return (server, process)
    }

    private static func serves(_ script: Spot) -> Bool {
        let paths = (try? FileManager.default.subpathsOfDirectory(atPath: script.folder.path)) ?? []
        let texts = paths.map(script.folder.appendingPathComponent).filter { sourceKinds.contains($0.pathExtension) }.compactMap { try? String(contentsOf: $0, encoding: .utf8) }
        return texts.contains { text in servingMarks.contains { text.contains($0) } }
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
