import Foundation

public final class Sentry: @unchecked Sendable {
    public let pid: pid_t
    private let input: FileHandle
    private let lock = NSLock()
    private let exit: DispatchSourceProcess

    public init?(program: URL, parent: pid_t = getpid()) {
        var ends: [Int32] = [0, 0]
        guard pipe(&ends) == 0 else { return nil }
        _ = fcntl(ends[1], F_SETFD, FD_CLOEXEC)
        var actions: posix_spawn_file_actions_t?
        posix_spawn_file_actions_init(&actions)
        defer { posix_spawn_file_actions_destroy(&actions) }
        posix_spawn_file_actions_adddup2(&actions, ends[0], STDIN_FILENO)
        posix_spawn_file_actions_addopen(&actions, STDOUT_FILENO, "/dev/null", O_WRONLY, 0)
        posix_spawn_file_actions_addopen(&actions, STDERR_FILENO, "/dev/null", O_WRONLY, 0)
        var attributes: posix_spawnattr_t?
        posix_spawnattr_init(&attributes)
        defer { posix_spawnattr_destroy(&attributes) }
        posix_spawnattr_setflags(&attributes, Int16(POSIX_SPAWN_SETPGROUP | POSIX_SPAWN_CLOEXEC_DEFAULT))
        posix_spawnattr_setpgroup(&attributes, 0)
        let words = [program.path, String(parent)].map { strdup($0) } + [nil]
        defer { words.forEach { free($0) } }
        var started: pid_t = 0
        let code = posix_spawn(&started, program.path, &actions, &attributes, words, environ)
        close(ends[0])
        guard code == 0 else {
            close(ends[1])
            return nil
        }
        signal(SIGPIPE, SIG_IGN)
        pid = started
        input = FileHandle(fileDescriptor: ends[1], closeOnDealloc: true)
        exit = DispatchSource.makeProcessSource(identifier: started, eventMask: .exit, queue: .global(qos: .utility))
        exit.setEventHandler { [started] in
            var status: Int32 = 0
            while waitpid(started, &status, 0) == -1, errno == EINTR {}
        }
        exit.resume()
    }

    public func keep(_ group: pid_t) {
        guard group > 1, group != getpgrp() else { return }
        send("+\(group) \(ProcessStart.of(group))\n")
    }

    public func drop(_ group: pid_t) {
        send("-\(group)\n")
    }

    public func end() {
        send("q\n")
    }

    private func send(_ line: String) {
        lock.withLock { try? input.write(contentsOf: Data(line.utf8)) }
    }
}
