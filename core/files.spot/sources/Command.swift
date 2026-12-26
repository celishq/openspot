import Foundation

/// A program that Files starts, such as `openspot`, found on the PATH, with a text on its stdin.
protocol Programs {
    /// Runs a program to its end, and gives back whether it succeeded. What it writes to stderr goes to the log of Files.
    @discardableResult
    func run(_ program: String, _ arguments: [String], input: String?) -> Bool
    /// What a program prints on stdout.
    func output(of program: String, _ arguments: [String]) -> String
}

/// Starts each program with `posix_spawnp`, which keeps it in the spot's process group, the link that tells Openspot which
/// spot asks, where Foundation's `Process` starts a group of its own.
struct Command: Programs {
    @discardableResult
    func run(_ program: String, _ arguments: [String], input: String?) -> Bool {
        Self.spawn(program, arguments, input: input, keepsErrors: true).code == 0
    }

    func output(of program: String, _ arguments: [String]) -> String {
        Self.output(of: program, arguments)
    }

    /// What a program prints on stdout.
    static func output(of program: String, _ arguments: [String]) -> String {
        spawn(program, arguments, input: nil, keepsErrors: false).output
    }

    private static func spawn(_ program: String, _ arguments: [String], input: String?, keepsErrors: Bool) -> (code: Int32, output: String) {
        var given: [Int32] = [0, 0]
        var said: [Int32] = [0, 0]
        guard pipe(&given) == 0, pipe(&said) == 0 else { return (1, "") }
        var actions: posix_spawn_file_actions_t?
        posix_spawn_file_actions_init(&actions)
        defer { posix_spawn_file_actions_destroy(&actions) }
        posix_spawn_file_actions_adddup2(&actions, given[0], 0)
        posix_spawn_file_actions_adddup2(&actions, said[1], 1)
        if !keepsErrors { posix_spawn_file_actions_addopen(&actions, 2, "/dev/null", O_WRONLY, 0) }
        for end in given + said { posix_spawn_file_actions_addclose(&actions, end) }
        let words = [program] + arguments
        let argv = words.map { strdup($0) } + [nil]
        defer { argv.forEach { free($0) } }
        var child: pid_t = 0
        let started = posix_spawnp(&child, program, &actions, nil, argv, environ)
        close(given[0])
        close(said[1])
        if let input { input.utf8CString.dropLast().withUnsafeBufferPointer { _ = write(given[1], $0.baseAddress, $0.count) } }
        close(given[1])
        let output = FileHandle(fileDescriptor: said[0], closeOnDealloc: true).readDataToEndOfFile()
        guard started == 0 else { return (1, "") }
        var status: Int32 = 0
        waitpid(child, &status, 0)
        return ((status >> 8) & 0xff, String(decoding: output, as: UTF8.self))
    }
}
