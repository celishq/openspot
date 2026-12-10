import Foundation

final class Lifeline: @unchecked Sendable {
    static let shared = Lifeline()

    private static let script = """
    trap '' INT TERM HUP
    groups=
    while read -r sign group; do
      case $sign in
        +) groups="$groups $group" ;;
        -) kept=; for g in $groups; do [ "$g" = "$group" ] || kept="$kept $g"; done; groups=$kept ;;
      esac
    done
    for g in $groups; do kill -TERM -- "-$g" 2>/dev/null; done
    n=0
    while [ $n -lt "$1" ]; do
      alive=; for g in $groups; do kill -0 -- "-$g" 2>/dev/null && alive=1; done
      [ -n "$alive" ] || exit 0
      sleep 0.1; n=$((n + 1))
    done
    for g in $groups; do kill -KILL -- "-$g" 2>/dev/null; done
    """

    private let lock = NSLock()
    private let stopPause: TimeInterval
    private var groups: Set<pid_t> = []
    private var writer: Int32 = -1
    private var keeper: pid_t = 0

    init(stopPause: TimeInterval = 2) {
        self.stopPause = stopPause
    }

    var id: pid_t {
        lock.withLock { keeper }
    }

    func enter(_ group: pid_t) {
        lock.withLock {
            guard groups.insert(group).inserted else { return }
            tell("+ \(group)\n")
        }
    }

    func leave(_ group: pid_t) {
        lock.withLock {
            guard groups.remove(group) != nil else { return }
            tell("- \(group)\n")
        }
    }

    func end() {
        lock.withLock {
            guard writer >= 0 else { return }
            close(writer)
            writer = -1
        }
    }

    private func tell(_ line: String) {
        if writer >= 0, send(line) { return }
        start()
        _ = send(groups.map { "+ \($0)\n" }.joined())
    }

    private func send(_ text: String) -> Bool {
        let bytes = Array(text.utf8)
        var offset = 0
        while offset < bytes.count {
            let count = bytes.withUnsafeBytes { write(writer, $0.baseAddress! + offset, bytes.count - offset) }
            if count > 0 {
                offset += count
            } else if errno != EINTR {
                return false
            }
        }
        return true
    }

    private func start() {
        if writer >= 0 { close(writer) }
        if keeper > 0 { _ = waitpid(keeper, nil, WNOHANG) }
        writer = -1
        keeper = 0
        var pipe: [Int32] = [-1, -1]
        guard Darwin.pipe(&pipe) == 0 else { return }
        _ = fcntl(pipe[1], F_SETFD, FD_CLOEXEC)
        signal(SIGPIPE, SIG_IGN)
        let started = ScriptProcess.detached(["/bin/sh", "-c", Self.script, "lifeline", String(Int(stopPause * 10))], input: pipe[0])
        close(pipe[0])
        guard let started else {
            close(pipe[1])
            return
        }
        writer = pipe[1]
        keeper = started
    }
}
