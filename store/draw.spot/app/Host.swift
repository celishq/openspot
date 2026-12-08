import Foundation

/// Openspot at the other end: the first word of the run on its arguments and stdin, then each later word that
/// `openspot serve` prints as a block of lines and a blank line, all answered on stdout.
final class Host: @unchecked Sendable {
    private let lock = NSLock()
    private let output: FileHandle
    private let command: @Sendable ([String]) -> Void
    private var isFirst = false
    private var afterFirst: (@MainActor @Sendable () -> Void)?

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
        let argv = (["/usr/bin/env", "openspot"] + words).map { strdup($0) } + [nil]
        defer { argv.forEach { free($0) } }
        var actions: posix_spawn_file_actions_t?
        posix_spawn_file_actions_init(&actions)
        defer { posix_spawn_file_actions_destroy(&actions) }
        posix_spawn_file_actions_addopen(&actions, STDIN_FILENO, "/dev/null", O_RDONLY, 0)
        posix_spawn_file_actions_addopen(&actions, STDOUT_FILENO, "/dev/null", O_WRONLY, 0)
        var child: pid_t = 0
        guard posix_spawn(&child, argv[0], &actions, nil, argv, environ) == 0 else { return }
        var status: Int32 = 0
        while waitpid(child, &status, 0) < 0, errno == EINTR {}
    }

    /// Hands the first word of the run, when it has one, as call 0, then reads the blocks that `openspot serve` prints on a
    /// thread of its own and hands each call to `take` on the main thread. It hands nil when the serving ends.
    func listen(_ take: @escaping @MainActor @Sendable (Call?) -> Void) {
        let arguments = Array(CommandLine.arguments.dropFirst())
        if !arguments.isEmpty {
            var input: [String] = []
            while let line = readLine(strippingNewline: true) { input.append(line) }
            lock.withLock { isFirst = true }
            let first = Call(lines: ["call=0"] + arguments.map { "arg=\($0)" } + input)
            if let first { DispatchQueue.main.async { take(first) } }
        }
        guard let words = serve() else { return ended(take) }
        let reading = Thread {
            var lines: [String] = []
            while let line = words.readLine() {
                if !line.isEmpty {
                    lines.append(line)
                    continue
                }
                let call = Call(lines: lines)
                lines = []
                if let call { DispatchQueue.main.async { take(call) } }
            }
            self.ended(take)
        }
        reading.name = "draw.host"
        reading.start()
    }

    /// Hands nil to `take` once the serving has ended, or, when another process serves the spot's words, once the first
    /// word has ended too.
    private func ended(_ take: @escaping @MainActor @Sendable (Call?) -> Void) {
        let isOpen = lock.withLock {
            if isFirst { afterFirst = { take(nil) } }
            return isFirst
        }
        if !isOpen { DispatchQueue.main.async { take(nil) } }
    }

    /// Prints one frame. Once the first word, call 0, ends, the end of a serving that never started follows.
    func send(_ frame: String) {
        let ended: (@MainActor @Sendable () -> Void)? = lock.withLock {
            output.write(Data((frame + (frame.hasSuffix("\n") ? "" : "\n") + "---\n").utf8))
            guard isFirst, frame.split(separator: "\n").contains("end=0") else { return nil }
            isFirst = false
            defer { afterFirst = nil }
            return afterFirst
        }
        if let ended { DispatchQueue.main.async { ended() } }
    }

    /// Starts `openspot serve` with `posix_spawn`, so that the link of the run reaches it. Gives the lines that it prints,
    /// or nil when it cannot start.
    private func serve() -> Lines? {
        var fromServe: [Int32] = [-1, -1]
        guard pipe(&fromServe) == 0 else { return nil }
        var actions: posix_spawn_file_actions_t?
        posix_spawn_file_actions_init(&actions)
        defer { posix_spawn_file_actions_destroy(&actions) }
        posix_spawn_file_actions_addopen(&actions, STDIN_FILENO, "/dev/null", O_RDONLY, 0)
        posix_spawn_file_actions_adddup2(&actions, fromServe[1], STDOUT_FILENO)
        for descriptor in fromServe { posix_spawn_file_actions_addclose(&actions, descriptor) }
        let words: [String] = ["/usr/bin/env", "openspot", "serve"]
        let argv = words.map { strdup($0) } + [nil]
        defer { argv.forEach { free($0) } }
        var child: pid_t = 0
        let started = posix_spawn(&child, argv[0], &actions, nil, argv, environ) == 0
        close(fromServe[1])
        guard started else {
            close(fromServe[0])
            return nil
        }
        return Lines(descriptor: fromServe[0])
    }
}

/// The lines that a descriptor gives, read one at a time.
final class Lines: @unchecked Sendable {
    private let handle: FileHandle
    private var rest = Data()

    init(descriptor: Int32) {
        handle = FileHandle(fileDescriptor: descriptor, closeOnDealloc: true)
    }

    /// The next line, without its end, or nil at the end.
    func readLine() -> String? {
        while true {
            if let end = rest.firstIndex(of: 10) {
                let line = String(decoding: rest[rest.startIndex..<end], as: UTF8.self)
                rest = Data(rest[(end + 1)...])
                return line
            }
            let data = handle.availableData
            guard !data.isEmpty else {
                guard !rest.isEmpty else { return nil }
                defer { rest = Data() }
                return String(decoding: rest, as: UTF8.self)
            }
            rest.append(data)
        }
    }
}
