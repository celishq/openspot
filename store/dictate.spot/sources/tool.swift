import Foundation

/// A command that the spot runs, such as `openspot clipboard paste` or `whisper-server`, found on its `PATH`.
enum Tool {
    /// The path of a command on the `PATH`, or nil when no folder of the `PATH` holds it.
    static func path(of name: String) -> String? {
        let folders = (ProcessInfo.processInfo.environment["PATH"] ?? "").split(separator: ":")
        return folders.map { "\($0)/\(name)" }.first { FileManager.default.isExecutableFile(atPath: $0) }
    }

    /// Runs a command and waits for it, and gives its stdout, or nil when it fails.
    static func output(of arguments: [String]) -> String? {
        let done = spawn(arguments)
        return done.status == 0 ? String(decoding: done.output, as: UTF8.self) : nil
    }

    /// Runs a command with a text on its stdin, and gives its exit code, its stdout and its stderr on the main queue. A
    /// command that runs longer than `limit` is stopped.
    static func run(_ arguments: [String], input: String = "", limit: TimeInterval? = nil, done: @escaping (Int32, String, String) -> Void = { _, _, _ in }) {
        DispatchQueue.global().async {
            let ran = spawn(arguments, input: Data(input.utf8), limit: limit)
            let words = (String(decoding: ran.output, as: UTF8.self), String(decoding: ran.errors, as: UTF8.self))
            DispatchQueue.main.async { done(ran.status, words.0, words.1) }
        }
    }

    /// Runs a command in this program's process group, hands it the bytes on its stdin, and gives back its status, what it
    /// printed and its errors. A command that runs longer than `limit` is stopped.
    static func spawn(_ words: [String], input: Data = Data(), limit: TimeInterval? = nil) -> (status: Int32, output: Data, errors: Data) {
        var ends: [[Int32]] = [[0, 0], [0, 0], [0, 0]]
        guard let name = words.first, ends.indices.allSatisfy({ pipe(&ends[$0]) == 0 }) else { return (1, Data(), Data()) }
        var actions: posix_spawn_file_actions_t?
        posix_spawn_file_actions_init(&actions)
        for (fd, end) in [ends[0][0], ends[1][1], ends[2][1]].enumerated() { posix_spawn_file_actions_adddup2(&actions, end, Int32(fd)) }
        for end in ends.joined() { posix_spawn_file_actions_addclose(&actions, end) }
        let arguments = words.map { strdup($0) } + [nil]
        var process: pid_t = 0
        let spawned = posix_spawnp(&process, name, &actions, nil, arguments, environ)
        posix_spawn_file_actions_destroy(&actions)
        arguments.forEach { free($0) }
        [ends[0][0], ends[1][1], ends[2][1]].forEach { close($0) }
        let given = FileHandle(fileDescriptor: ends[0][1], closeOnDealloc: true)
        let printed = FileHandle(fileDescriptor: ends[1][0], closeOnDealloc: true)
        let failed = FileHandle(fileDescriptor: ends[2][0], closeOnDealloc: true)
        guard spawned == 0 else { return (127, Data(), Data("Openspot cannot run `\(name)`.".utf8)) }
        let stop = DispatchWorkItem { kill(process, SIGTERM) }
        if let limit { DispatchQueue.global().asyncAfter(deadline: .now() + limit, execute: stop) }
        var errors = Data()
        let reading = DispatchGroup()
        DispatchQueue.global().async(group: reading) { errors = failed.readDataToEndOfFile() }
        try? given.write(contentsOf: input)
        try? given.close()
        let output = printed.readDataToEndOfFile()
        reading.wait()
        var status: Int32 = 0
        waitpid(process, &status, 0)
        stop.cancel()
        return (status & 0x7f == 0 ? (status >> 8) & 0xff : 128 + status & 0x7f, output, errors)
    }
}
