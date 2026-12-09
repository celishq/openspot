import Foundation

/// Openspot at the other end, through its Swift helper: the calls, stops and events of Draw, and each frame that Draw
/// prints on stdout.
final class Host: @unchecked Sendable {
    private let lock = NSLock()
    private let output: FileHandle
    private let command: @Sendable ([String]) -> Void

    /// The host that reads what Draw prints from `output`, and that hands the words of each call of `openspot` to
    /// `command`.
    init(output: FileHandle = .standardOutput, command: @escaping @Sendable ([String]) -> Void = Host.openspot) {
        self.output = output
        self.command = command
    }

    /// Runs `openspot` with these words, such as `notify Saved`, for the call that Draw answers.
    func call(_ words: [String]) {
        command(words)
    }

    /// Runs the `openspot` command of the Mac with these words for the call that Draw answers, and waits for its end.
    static func openspot(_ words: [String]) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        process.arguments = ["openspot"] + words
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = FileHandle.nullDevice
        guard (try? process.run()) != nil else { return }
        process.waitUntilExit()
    }

    /// Hands each call, stop and `away` to `take` on the main thread, then nil when the calls end.
    func listen(_ take: @escaping @MainActor @Sendable (Word?) -> Void) {
        Openspot.calls { call in
            MainActor.assumeIsolated { take(Word(call)) }
        } stop: { id in
            MainActor.assumeIsolated { take(Int(id).map(Word.stop)) }
        } event: { event in
            guard event.name == "openspot.panel.away" else { return }
            MainActor.assumeIsolated { take(.away) }
        } end: {
            MainActor.assumeIsolated { take(nil) }
        }
    }

    /// Prints one frame.
    func send(_ frame: String) {
        lock.withLock {
            output.write(Data((frame + (frame.hasSuffix("\n") ? "" : "\n") + "---\n").utf8))
        }
    }
}
