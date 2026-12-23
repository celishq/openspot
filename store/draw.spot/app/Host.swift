import Foundation

/// Openspot at the other end of stdin and stdout. It writes each call as a block of lines and a blank line, and takes
/// each frame that Draw prints.
final class Host: @unchecked Sendable {
    private let lock = NSLock()
    private let output: FileHandle
    private let command: @Sendable ([String]) -> Void

    /// The host that reads what Draw prints from `output`, and that hands the words of each call of `openspot` to
    /// `command`.
    init(output: FileHandle = .standardOutput, command: @escaping @Sendable ([String]) -> Void = { _ = openspot($0) }) {
        self.output = output
        self.command = command
    }

    /// Runs `openspot` with these words, such as `notify Saved`, for the call that Draw answers.
    func call(_ words: [String]) {
        command(words)
    }

    /// Moves a file to the Trash through Openspot, since the sandbox keeps the Trash from a spot.
    func trash(_ file: URL) throws {
        call(["file", "remove", file.path])
        if FileManager.default.fileExists(atPath: file.path) { throw CocoaError(.fileWriteNoPermission) }
    }

    /// Says that a board or a folder with this title could not go to the Trash.
    func refused(_ title: String) {
        call(["notify", "--failure", "Draw cannot move \(title) to the Trash, so it stays."])
    }

    /// Shows files selected in Finder.
    static func reveal(_ files: [URL]) {
        _ = openspot(["file", "open"] + files.map(\.path) + ["--reveal"])
    }

    /// Reads the blocks of stdin on a thread of its own and hands each call to `take` on the main thread. It hands nil
    /// when stdin closes, which is how Openspot says that it no longer wants Draw.
    func listen(_ take: @escaping @MainActor @Sendable (Call?) -> Void) {
        let reading = Thread {
            var lines: [String] = []
            while let line = readLine(strippingNewline: true) {
                if !line.isEmpty {
                    lines.append(line)
                    continue
                }
                let call = Call(lines: lines)
                lines = []
                if let call { DispatchQueue.main.async { take(call) } }
            }
            DispatchQueue.main.async { take(nil) }
        }
        reading.name = "draw.host"
        reading.start()
    }

    /// Prints one frame.
    func send(_ frame: String) {
        lock.withLock {
            output.write(Data((frame + (frame.hasSuffix("\n") ? "" : "\n") + "---\n").utf8))
        }
    }
}
