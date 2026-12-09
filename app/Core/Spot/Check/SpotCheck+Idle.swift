import Foundation
import os

extension SpotCheck {
    static let awayLimit: TimeInterval = 5
    static let servingMarks = ["openspot_calls", "openspot calls", "Openspot.calls"]
    static let sourceKinds: Set<String> = ["js", "sh", "swift"]

    @MainActor
    static func serveFaults(of script: Spot, in runs: SpotRuns, limit: TimeInterval) async -> [String] {
        let answer = OSAllocatedUnfairLock(initialState: (isOpen: false, strays: false))
        guard !script.showsAtLaunch, let word = idleWord(of: script), let (server, process, frames) = await served(script, word, in: runs, limit: limit, answer: answer) else { return [] }
        let isEnded = await isEnded(frames, within: limit, clock: runs.clock)
        let isAnswered = answer.withLock { state in
            state.isOpen = false
            return isEnded && !state.strays
        }
        server.settle(isWanted: false)
        let hasExited = await exit(of: process.script, within: awayLimit, clock: runs.clock)
        server.end()
        process.stop()
        let unanswered = "\(script.name) serves its calls but answered a served \(word.handler) with a frame that doesn't start with call=<n>, or with no end=<n> in \(Int(limit)) seconds. Start each frame of a call with call=<n>, and end the call with end=<n>."
        let alive = "\(script.name) serves its calls but is still running after \(EventName.panelAway), so its process stays alive while nothing shows it. Exit on that word once it has no work left."
        return (isAnswered ? [] : [unanswered]) + (hasExited ? [] : [alive])
    }

    @MainActor
    private static func isEnded(_ frames: AsyncThrowingStream<String, Error>, within limit: TimeInterval, clock: RunClock) async -> Bool {
        await first(within: limit, clock: clock) { done in
            Task { @MainActor in
                do {
                    for try await _ in frames {}
                    done(true)
                } catch {
                    done(false)
                }
            }
        }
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
    private static func served(_ script: Spot, _ word: Message, in runs: SpotRuns, limit: TimeInterval, answer: OSAllocatedUnfairLock<(isOpen: Bool, strays: Bool)>) async -> (SpotServer, SpotProcess, AsyncThrowingStream<String, Error>)? {
        guard case .process = FrameSource(script) else { return nil }
        let run = runs.run(for: script)
        let (stream, _, started) = runs.frames(of: script, word, limit: limit, reason: word.handler, variables: [:], call: nil)
        guard let process = started else { return nil }
        run.hold(process)
        Task { @MainActor in
            var owner = CallOwner()
            do {
                for try await printed in stream {
                    let isMark = FrameRoot(text: printed).isMark
                    let taker = process.server?.route(printed, marks: CallMarks(blocks: TextBlock.blocks(in: printed)), isMark: isMark, owner: &owner).taker
                    if taker == .outside, !isMark { answer.withLock { $0.strays = $0.strays || $0.isOpen } }
                }
            } catch {}
        }
        let opened = OSAllocatedUnfairLock<AsyncThrowingStream<String, Error>?>(initialState: nil)
        let isServing = await first(within: limit, clock: runs.clock) { done in
            run.callRoute.onServe = {
                answer.withLock { $0.isOpen = true }
                let frames = process.server?.open(word).stream
                opened.withLock { $0 = frames }
                done(true)
            }
            process.script.onExit { _ in done(false) }
        }
        run.callRoute.onServe = {}
        guard isServing, let server = process.server, let frames = opened.withLock({ $0 }) else {
            process.stop()
            return nil
        }
        return (server, process, frames)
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
