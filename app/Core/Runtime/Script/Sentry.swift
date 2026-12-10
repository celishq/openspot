import Foundation

public final class Sentry: @unchecked Sendable {
    private static let restartLimit = 16

    private let program: URL
    private let parent: pid_t
    private let lock = NSLock()
    private var input: FileHandle?
    private var exit: DispatchSourceProcess?
    private var started: pid_t = 0
    private var restarts = 0

    public init?(program: URL, parent: pid_t = getpid()) {
        self.program = program
        self.parent = parent
        guard start() else { return nil }
    }

    public static func guardOpenspot() {
        guard let sentry = Bundle.main.executableURL.flatMap({ Sentry(program: $0.deletingLastPathComponent().appendingPathComponent("openspot-sentry")) }) else { return }
        ProcessGroups.guarded(by: sentry)
    }

    public var pid: pid_t {
        lock.withLock { started }
    }

    func keep(_ group: pid_t, start: UInt64) {
        send("+\(group) \(start)\n")
    }

    func drop(_ group: pid_t) {
        send("-\(group)\n")
    }

    private func start(keeping held: [(group: pid_t, start: UInt64)] = []) -> Bool {
        var ends: [Int32] = [0, 0]
        guard pipe(&ends) == 0 else { return false }
        _ = fcntl(ends[1], F_SETFD, FD_CLOEXEC)
        let lines = Array(held.map { "+\($0.group) \($0.start)\n" }.joined().utf8)
        guard lines.withUnsafeBytes({ write(ends[1], $0.baseAddress, $0.count) }) == lines.count else {
            close(ends[0])
            close(ends[1])
            return false
        }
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
        var id: pid_t = 0
        let code = posix_spawn(&id, program.path, &actions, &attributes, words, environ)
        close(ends[0])
        guard code == 0 else {
            close(ends[1])
            return false
        }
        signal(SIGPIPE, SIG_IGN)
        let watch = DispatchSource.makeProcessSource(identifier: id, eventMask: .exit, queue: .global(qos: .utility))
        watch.setEventHandler { [self] in
            var status: Int32 = 0
            while waitpid(id, &status, 0) == -1, errno == EINTR {}
            restart()
        }
        lock.withLock {
            started = id
            input = FileHandle(fileDescriptor: ends[1], closeOnDealloc: true)
            exit?.cancel()
            exit = watch
        }
        watch.resume()
        return true
    }

    private func restart() {
        let mayStart = lock.withLock {
            restarts += 1
            input = nil
            return restarts <= Self.restartLimit
        }
        guard mayStart else { return }
        _ = start(keeping: ProcessGroups.live)
    }

    private func send(_ line: String) {
        lock.withLock { try? input?.write(contentsOf: Data(line.utf8)) }
    }
}
