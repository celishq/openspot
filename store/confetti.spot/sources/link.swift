import Foundation

/// One call of Openspot: its number, its arguments and the lines of its message.
struct Call {
    let id: String
    let arguments: [String]
    let input: [String]

    /// The first value of a key in its message, such as `setting.look` of `setting.look=gold`.
    func value(_ key: String) -> String? {
        input.first { $0.hasPrefix("\(key)=") }.map { Link.plain(String($0.dropFirst(key.count + 1))) }
    }
}

/// The two ways of a spot that serves (protocol: Serve more words): the first word, from the arguments and stdin, and each
/// later word that `openspot serve` prints, all answered on stdout. Each frame is one write.
enum Link {
    /// Hands the first word, when the run has one, then each call and each stop that `openspot serve` prints, to the main
    /// queue, then the end of the serving.
    static func listen(call: @escaping (Call) -> Void, stop: @escaping (String) -> Void, end: @escaping () -> Void) {
        let arguments = Array(CommandLine.arguments.dropFirst())
        if !arguments.isEmpty {
            var input: [String] = []
            while let line = readLine() { input.append(line) }
            first.withLock { $0 = true }
            let given = Call(id: "", arguments: arguments, input: input)
            DispatchQueue.main.async { call(given) }
        }
        guard let words = serve() else { return ended(end) }
        Thread {
            var id: String?
            var stopped: String?
            var arguments: [String] = []
            var input: [String] = []
            while let line = words.readLine() {
                if line.isEmpty {
                    if let id {
                        let next = Call(id: id, arguments: arguments, input: input)
                        DispatchQueue.main.async { call(next) }
                    } else if let stopped {
                        DispatchQueue.main.async { stop(stopped) }
                    }
                    (id, stopped, arguments, input) = (nil, nil, [], [])
                } else if line.hasPrefix("call=") {
                    id = String(line.dropFirst(5))
                } else if line.hasPrefix("stop=") {
                    stopped = String(line.dropFirst(5))
                } else if line.hasPrefix("arg=") {
                    arguments.append(plain(String(line.dropFirst(4))))
                } else if id != nil {
                    input.append(line)
                }
            }
            ended(end)
        }.start()
    }

    /// Hands the end to the main queue once the serving has ended, or, when another process serves the spot's words, once
    /// the first word has ended too.
    private static func ended(_ end: @escaping () -> Void) {
        let isOpen = first.withLock { isOpen in
            if isOpen { afterFirst.withLock { $0 = end } }
            return isOpen
        }
        if !isOpen { DispatchQueue.main.async(execute: end) }
    }

    /// Starts `openspot serve` with `posix_spawn`, so that the link of the run reaches it. Gives the lines that it prints,
    /// or nil when it cannot start.
    private static func serve() -> Lines? {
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

    /// Starts the output of a call.
    static func start(_ id: String) {
        write("call=\(id)\n---\n", call: id)
    }

    /// Prints a frame.
    static func frame(_ text: String) {
        write(text + "\n---\n")
    }

    /// Shows a toast through `openspot notify` for the call that plays, and waits for its end.
    static func toast(_ text: String) {
        let words = ["notify", text]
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

    /// Ends a call.
    static func end(_ id: String) {
        write("end=\(id)\n---\n", call: id)
    }

    /// Writes text as a value: a backslash as `\\` and a new line as `\n`.
    static func value(_ text: String) -> String {
        text.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\n", with: "\\n")
    }

    /// The real text of a value: `\n` as a new line and `\\` as a backslash.
    static func plain(_ text: String) -> String {
        var result = ""
        var escaped = false
        for character in text {
            if escaped {
                result += character == "n" ? "\n" : character == "\\" ? "\\" : "\\\(character)"
                escaped = false
            } else if character == "\\" {
                escaped = true
            } else {
                result.append(character)
            }
        }
        return result
    }

    private static let first = Locked(false)
    private static let afterFirst = Locked<(() -> Void)?>(nil)

    /// Writes to stdout. Once the first word ends, the end of a serving that never started follows.
    private static func write(_ text: String, call id: String? = nil) {
        FileHandle.standardOutput.write(Data(text.utf8))
        guard id == "", text.hasPrefix("end=") else { return }
        first.withLock { $0 = false }
        if let end = afterFirst.withLock({ $0 }) { DispatchQueue.main.async(execute: end) }
    }
}

/// A value behind a lock, for the threads of the link.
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

/// The lines that a descriptor gives, read one at a time.
final class Lines {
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
