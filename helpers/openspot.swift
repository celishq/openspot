import Foundation

/// One call of Openspot: its number, its link, its arguments and the lines of its message.
struct Call {
    let id: String
    var link: String?
    let arguments: [String]
    let input: [String]

    /// The first value of a key in its message, such as `setting.look` of `setting.look=gold`.
    func value(_ key: String) -> String? {
        input.first { $0.hasPrefix("\(key)=") }.map { Openspot.plain(String($0.dropFirst(key.count + 1))) }
    }
}

/// The two ways of a spot that serves (protocol: Serve later calls): the first word, from the arguments and stdin, as
/// call 0, and each later word that `openspot calls` prints, all answered on stdout. Each frame is one write.
enum Openspot {
    /// The number of the first word's call.
    static let firstID = "0"

    /// Hands the first word, when the run has one, once `openspot calls` serves or has failed, then each call and each
    /// stop that it prints, to the main queue, then the end of the serving.
    static func calls(call: @escaping (Call) -> Void, stop: @escaping (String) -> Void, end: @escaping () -> Void) {
        let arguments = Array(CommandLine.arguments.dropFirst())
        let lines = calls()
        if !arguments.isEmpty {
            var input: [String] = []
            while let line = readLine() { input.append(line) }
            _ = lines?.readLine()
            first.withLock { $0 = true }
            let given = Call(id: firstID, link: nil, arguments: arguments, input: input)
            DispatchQueue.main.async { call(given) }
        }
        guard let lines else { return ended(end) }
        Thread {
            var id: String?
            var link: String?
            var stopped: String?
            var arguments: [String] = []
            var input: [String] = []
            while let line = lines.readLine() {
                if line.isEmpty {
                    if let id {
                        let next = Call(id: id, link: link, arguments: arguments, input: input)
                        if let link { links.withLock { $0 = Array(($0.filter { $0.id != id } + [(id, link)]).suffix(linkLimit)) } }
                        DispatchQueue.main.async {
                            playing.withLock { $0 = next.link }
                            call(next)
                            playing.withLock { $0 = nil }
                        }
                    } else if let stopped {
                        DispatchQueue.main.async { stop(stopped) }
                    }
                    (id, link, stopped, arguments, input) = (nil, nil, nil, [], [])
                } else if line.hasPrefix("call=") {
                    id = String(line.dropFirst(5))
                } else if line.hasPrefix("token=") {
                    link = String(line.dropFirst(6))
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

    /// Starts `openspot calls`, and gives the lines that it prints, or nil when it cannot start.
    private static func calls() -> Lines? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        process.arguments = ["openspot", "calls"]
        process.standardInput = FileHandle.nullDevice
        let output = Pipe()
        process.standardOutput = output
        guard (try? process.run()) != nil else { return nil }
        return Lines(handle: output.fileHandleForReading)
    }

    /// Runs the `openspot` command with these words, such as `notify Saved`, with the link of the open call of that id, or
    /// else of the call whose handler runs, and waits for its end without running the main queue.
    static func openspot(_ words: [String], for id: String? = nil) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        process.arguments = ["openspot"] + words
        let given = id.map { id in links.withLock { $0.first { $0.id == id }?.link } }
        if let link = given ?? playing.withLock({ $0 }) { process.environment = ProcessInfo.processInfo.environment.merging(["OPENSPOT_LINK": link]) { $1 } }
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = FileHandle.nullDevice
        let done = DispatchSemaphore(value: 0)
        process.terminationHandler = { _ in done.signal() }
        guard (try? process.run()) != nil else { return }
        done.wait()
    }

    /// Prints a frame, for the call of that id when one is given, or else for the first word while it is open.
    static func frame(_ text: String, for id: String? = nil) {
        write((id.map { "call=\($0)\n\n" } ?? "") + text + "\n---\n")
    }

    /// Ends a call.
    static func end(_ id: String) {
        write("end=\(id)\n---\n")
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
    private static let playing = Locked<String?>(nil)
    private static let links = Locked<[(id: String, link: String)]>([])
    private static let linkLimit = 64
    private static let afterFirst = Locked<(() -> Void)?>(nil)

    /// Writes frames to stdout in one write, and drops the link of each call that they end. Once the first word ends, the
    /// end of a serving that never started follows.
    static func write(_ text: String) {
        FileHandle.standardOutput.write(Data(text.utf8))
        let ended = text.split(separator: "\n").filter { $0.hasPrefix("end=") }.map { String($0.dropFirst(4)) }
        if !ended.isEmpty { links.withLock { $0.removeAll { ended.contains($0.id) } } }
        guard ended.contains(firstID) else { return }
        let wasOpen = first.withLock { isOpen in
            defer { isOpen = false }
            return isOpen
        }
        if wasOpen, let end = afterFirst.withLock({ $0 }) { DispatchQueue.main.async(execute: end) }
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
