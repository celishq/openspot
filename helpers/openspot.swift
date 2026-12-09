import Foundation

/// One call of Openspot: its number, its token, its arguments and the lines that stdin would hold for it.
struct Call {
    let id: String
    let token: String?
    let arguments: [String]
    let input: [String]

    /// The word of the call, such as `show` or `press`.
    var word: String {
        arguments.first ?? ""
    }

    /// The first value of a key in its lines, such as `setting.look` of `setting.look=gold`.
    func value(_ key: String) -> String? {
        Openspot.value(key, in: input)
    }
}

/// One event that the spot hears, such as `openspot.panel.away`: its name and the lines that stdin would hold for it. It
/// has no number, no token and no answer.
struct Event {
    let name: String
    let input: [String]

    /// The first value of a key in its lines, such as `input.openspot.cpu`.
    func value(_ key: String) -> String? {
        Openspot.value(key, in: input)
    }
}

/// The two ways of a spot that serves (protocol: Serve later calls): the first word, from the arguments and stdin, as
/// call 0, then each later call, stop and event that `openspot calls` prints, all answered on stdout.
enum Openspot {
    /// Reads the first word, starts `openspot calls` and reads its `serve=`, then hands the first call, each later call,
    /// each stop and each event to the main queue, one at a time. It hands `end` to the main queue when `openspot calls`
    /// ends, or, when the spot does not serve, such as outside Openspot or while another process serves, once the first
    /// call has ended. It takes the token of the first call out of the environment, so that only `run` gives a token.
    static func calls(call: @escaping (Call) -> Void, stop: @escaping (String) -> Void = { _ in }, event: @escaping (Event) -> Void = { _ in }, end: @escaping () -> Void = { exit(0) }) {
        var input: [String] = []
        while let line = readLine() { input.append(line) }
        let token = ProcessInfo.processInfo.environment[linkVariable]
        unsetenv(linkVariable)
        let first = Call(id: firstID, token: token, arguments: Array(CommandLine.arguments.dropFirst()), input: input)
        let lines = token.flatMap(served)
        state.withLock { $0.end = lines == nil ? end : nil }
        DispatchQueue.main.async { call(first) }
        guard let lines else { return }
        Thread {
            var block: [String] = []
            while let line = lines.readLine() {
                guard line.isEmpty else {
                    block.append(line)
                    continue
                }
                guard let head = block.first else { continue }
                let rest = Array(block.dropFirst())
                block = []
                if let id = field("call", of: head) {
                    let next = Call(
                        id: id,
                        token: rest.lazy.compactMap { field("token", of: $0) }.first,
                        arguments: rest.compactMap { field("arg", of: $0) }.map(plain),
                        input: rest.filter { field("token", of: $0) == nil && field("arg", of: $0) == nil }
                    )
                    DispatchQueue.main.async { call(next) }
                } else if let id = field("stop", of: head) {
                    DispatchQueue.main.async { stop(id) }
                } else if let name = field("event", of: head) {
                    let heard = Event(name: name, input: rest)
                    DispatchQueue.main.async { event(heard) }
                }
            }
            DispatchQueue.main.async(execute: end)
        }.start()
    }

    /// Prints a frame of a call, or a frame of no call, in one write.
    static func frame(_ text: String, for call: Call?) {
        write((call.map { "call=\($0.id)\n" } ?? "") + text + "\n---\n")
    }

    /// Marks the start of the answer of a call, which counts as its first frame, so that a call that waits on people,
    /// such as an overlay, outlasts the limit to its first frame.
    static func start(_ call: Call) {
        write("call=\(call.id)\n---\n")
    }

    /// Ends a call. When the spot does not serve, the end of the first call hands `end` of `calls` to the main queue.
    static func end(_ call: Call) {
        write("end=\(call.id)\n---\n")
        guard call.id == firstID, let end = state.withLock({ state in defer { state.end = nil }; return state.end }) else { return }
        DispatchQueue.main.async(execute: end)
    }

    /// Runs the `openspot` command with these words, such as `["notify", "Saved"]`, with the token of the call it runs
    /// for, or with none for an event, and hands its status, its output and the last line of its errors to the main queue.
    static func run(_ words: [String], for call: Call?, input: String? = nil, then: @escaping (Int32, String, String) -> Void = { _, _, _ in }) {
        guard let child = Child(["openspot"] + words, token: call?.token, takesInput: input != nil) else {
            return DispatchQueue.main.async { then(1, "", "Openspot cannot run `openspot`.") }
        }
        if let input, let given = child.input {
            given.write(Data(input.utf8))
            try? given.close()
        }
        let read = DispatchGroup()
        let texts = Locked(["", ""])
        for (index, handle) in [child.output, child.errors].enumerated() {
            DispatchQueue.global().async(group: read) {
                let text = String(decoding: handle.readDataToEndOfFile(), as: UTF8.self)
                texts.withLock { $0[index] = text }
            }
        }
        read.notify(queue: .global()) {
            let status = child.wait()
            let (text, fault) = texts.withLock { ($0[0], $0[1].split(separator: "\n").last.map(String.init) ?? "") }
            DispatchQueue.main.async { then(status, text, fault) }
        }
    }

    /// Writes text as a value: a backslash as `\\`, a new line as `\n` and a carriage return as `\r`.
    static func value(_ text: String) -> String {
        text.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\n", with: "\\n").replacingOccurrences(of: "\r", with: "\\r")
    }

    /// The real text of a value: `\n` as a new line, `\r` as a carriage return and `\\` as a backslash.
    static func plain(_ text: String) -> String {
        var result = ""
        var escaped = false
        for character in text {
            if escaped {
                result += character == "n" ? "\n" : character == "r" ? "\r" : character == "\\" ? "\\" : "\\\(character)"
                escaped = false
            } else if character == "\\" {
                escaped = true
            } else {
                result.append(character)
            }
        }
        return result
    }

    fileprivate static func value(_ key: String, in input: [String]) -> String? {
        input.lazy.compactMap { field(key, of: $0) }.first.map(plain)
    }

    private static let firstID = "0"
    private static let linkVariable = "OPENSPOT_LINK"
    private static let state = Locked(State())

    private struct State {
        var end: (() -> Void)?
    }

    private static func field(_ key: String, of line: String) -> String? {
        line.hasPrefix("\(key)=") ? String(line.dropFirst(key.count + 1)) : nil
    }

    private static func served(token: String) -> Lines? {
        guard let child = Child(["openspot", "calls"], token: token, takesInput: false) else { return nil }
        Thread.detachNewThread { _ = child.errors.readDataToEndOfFile() }
        let lines = Lines(handle: child.output)
        Thread.detachNewThread { _ = child.wait() }
        guard let first = lines.readLine(), first.hasPrefix("serve=") else { return nil }
        return lines
    }

    private static func write(_ text: String) {
        FileHandle.standardOutput.write(Data(text.utf8))
    }
}

/// A value behind a lock, for the threads of the helper.
final class Locked<Value>: @unchecked Sendable {
    private let lock = NSLock()
    private var value: Value

    init(_ value: Value) {
        self.value = value
    }

    func withLock<Result>(_ body: (inout Value) -> Result) -> Result {
        lock.withLock { body(&value) }
    }
}

/// The lines that a file handle gives, read one at a time.
final class Lines: @unchecked Sendable {
    private let handle: FileHandle
    private var rest = Data()

    init(handle: FileHandle) {
        self.handle = handle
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

/// A program that the helper starts with `posix_spawn`, which keeps the descriptor through which `openspot` reaches
/// Openspot, where Foundation's `Process` closes it.
final class Child: @unchecked Sendable {
    let input: FileHandle?
    let output: FileHandle
    let errors: FileHandle
    private let id: pid_t

    /// Starts the words on the PATH with this token in `OPENSPOT_LINK`, or with none, and fails when it cannot start.
    init?(_ words: [String], token: String?, takesInput: Bool) {
        var ends = [[Int32]](repeating: [-1, -1], count: 3)
        for index in 0..<3 {
            guard pipe(&ends[index]) == 0 else { return nil }
            ends[index].forEach { _ = fcntl($0, F_SETFD, FD_CLOEXEC) }
        }
        var actions: posix_spawn_file_actions_t?
        posix_spawn_file_actions_init(&actions)
        defer { posix_spawn_file_actions_destroy(&actions) }
        if takesInput {
            posix_spawn_file_actions_adddup2(&actions, ends[0][0], STDIN_FILENO)
        } else {
            posix_spawn_file_actions_addopen(&actions, STDIN_FILENO, "/dev/null", O_RDONLY, 0)
        }
        posix_spawn_file_actions_adddup2(&actions, ends[1][1], STDOUT_FILENO)
        posix_spawn_file_actions_adddup2(&actions, ends[2][1], STDERR_FILENO)
        var variables = ProcessInfo.processInfo.environment
        variables["OPENSPOT_LINK"] = token
        let argv = (["/usr/bin/env"] + words).map { strdup($0) } + [nil]
        let envp = variables.map { strdup("\($0.key)=\($0.value)") } + [nil]
        defer { (argv + envp).forEach { free($0) } }
        var child: pid_t = 0
        let started = posix_spawn(&child, "/usr/bin/env", &actions, nil, argv, envp) == 0
        close(ends[0][0])
        close(ends[1][1])
        close(ends[2][1])
        guard started else {
            [ends[0][1], ends[1][0], ends[2][0]].forEach { close($0) }
            return nil
        }
        id = child
        if takesInput {
            input = FileHandle(fileDescriptor: ends[0][1], closeOnDealloc: true)
        } else {
            close(ends[0][1])
            input = nil
        }
        output = FileHandle(fileDescriptor: ends[1][0], closeOnDealloc: true)
        errors = FileHandle(fileDescriptor: ends[2][0], closeOnDealloc: true)
    }

    /// Waits for the end of the program and gives its status.
    func wait() -> Int32 {
        var status: Int32 = 0
        while waitpid(id, &status, 0) < 0, errno == EINTR {}
        return (status & 0x7f) == 0 ? (status >> 8) & 0xff : 128 + (status & 0x7f)
    }
}
