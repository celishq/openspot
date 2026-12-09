import Foundation

/// Openspot at the other end, through the Swift helper of Openspot: the words of the run, and the frames that answer
/// them.
final class Host: @unchecked Sendable {
    private let write: @Sendable (String) -> Void
    private let command: @Sendable ([String]) -> Void

    /// The host that hands what Draw prints to `write`, and the words of each call of `openspot` to `command`.
    init(write: @escaping @Sendable (String) -> Void = { Openspot.write($0) }, command: @escaping @Sendable ([String]) -> Void = { Openspot.openspot($0) }) {
        self.write = write
        self.command = command
    }

    /// Runs `openspot` with these words, such as `notify Saved`, for the call that Draw answers.
    func call(_ words: [String]) {
        command(words)
    }

    /// Hands each word of the run to `take` on the main thread, then nil when the words are over.
    func listen(_ take: @escaping @MainActor @Sendable (Word?) -> Void) {
        Openspot.calls { call in
            MainActor.assumeIsolated { take(Word(call)) }
        } stop: { id in
            MainActor.assumeIsolated { take(Int(id).map(Word.stop)) }
        } end: {
            MainActor.assumeIsolated { take(nil) }
        }
    }

    /// Prints one frame.
    func send(_ frame: String) {
        write(frame + (frame.hasSuffix("\n") ? "" : "\n") + "---\n")
    }

    /// Prints one frame for a call, which ends it unless `ends` is false.
    func answer(_ frame: String, to call: Int, ends: Bool = true) {
        send("call=\(call)\n\n" + frame + (frame.hasSuffix("\n") ? "" : "\n") + (ends ? "\nend=\(call)\n" : ""))
    }
}
