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
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        process.arguments = ["openspot"] + words
        var environment = ProcessInfo.processInfo.environment
        environment[linkVariable] = call?.token
        process.environment = environment
        let given = Pipe()
        let output = Pipe()
        let errors = Pipe()
        process.standardInput = input == nil ? FileHandle.nullDevice : given
        process.standardOutput = output
        process.standardError = errors
        do {
            try process.run()
        } catch {
            return DispatchQueue.main.async { then(1, "", "Openspot cannot run `openspot`.") }
        }
        if let input {
            given.fileHandleForWriting.write(Data(input.utf8))
            try? given.fileHandleForWriting.close()
        }
        let read = DispatchGroup()
        let texts = Locked(["", ""])
        for (index, pipe) in [output, errors].enumerated() {
            DispatchQueue.global().async(group: read) {
                let text = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
                texts.withLock { $0[index] = text }
            }
        }
        read.notify(queue: .global()) {
            process.waitUntilExit()
            let (text, fault) = texts.withLock { ($0[0], $0[1].split(separator: "\n").last.map(String.init) ?? "") }
            DispatchQueue.main.async { then(process.terminationStatus, text, fault) }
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
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        process.arguments = ["openspot", "calls"]
        var environment = ProcessInfo.processInfo.environment
        environment[linkVariable] = token
        process.environment = environment
        process.standardInput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        let output = Pipe()
        process.standardOutput = output
        guard (try? process.run()) != nil else { return nil }
        let lines = Lines(handle: output.fileHandleForReading)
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
