import Darwin

struct Group {
    let id: pid_t
    let start: UInt64

    var isSame: Bool {
        guard start != 0 else { return false }
        let now = ProcessStart.of(id)
        return now == start || now == 0 && !isEmpty
    }

    var isEmpty: Bool {
        kill(-id, 0) != 0
    }
}

let limit = 1024
let stopPause: UInt32 = 2
var groups: [Group] = []
var rest: [UInt8] = []
var own: Set<pid_t> = [getpgrp()]

@MainActor func take(_ line: String) {
    let words = line.dropFirst().split(separator: " ")
    switch line.first {
    case "+":
        guard words.count == 2, let id = pid_t(words[0]), let start = UInt64(words[1]), id > 1, !own.contains(id) else { return }
        groups.removeAll { $0.id == id || $0.isEmpty }
        guard groups.count < limit else { return }
        groups.append(Group(id: id, start: start))
    case "-":
        guard let id = words.first.flatMap({ pid_t($0) }) else { return }
        groups.removeAll { $0.id == id }
    default:
        break
    }
}

@MainActor func readInput() -> Bool {
    var buffer = [UInt8](repeating: 0, count: 4096)
    while true {
        let count = read(STDIN_FILENO, &buffer, buffer.count)
        if count == 0 { return false }
        if count < 0 { return errno == EAGAIN || errno == EINTR }
        rest += buffer[0..<count]
        while let end = rest.firstIndex(of: 10) {
            take(String(decoding: rest[..<end], as: UTF8.self))
            rest.removeSubrange(...end)
        }
        if rest.count > 4096 { rest = [] }
    }
}

@MainActor func stopAll() -> Never {
    let live = groups.filter(\.isSame)
    let ids = Set(live.map(\.id))
    let tree = ProcessTree.read()
    let outside = tree.descendants(of: tree.nodes.filter { ids.contains($0.group) }).filter { !ids.contains($0.group) }
    live.forEach { kill(-$0.id, SIGTERM) }
    outside.forEach { kill($0.id, SIGTERM) }
    if !live.isEmpty {
        sleep(stopPause)
        live.filter(\.isSame).forEach { kill(-$0.id, SIGKILL) }
        outside.filter { ProcessTree.node(of: $0.id)?.start == $0.start }.forEach { kill($0.id, SIGKILL) }
    }
    exit(0)
}

guard CommandLine.arguments.count == 2, let parent = pid_t(CommandLine.arguments[1]) else { exit(2) }
own.insert(getpgid(parent))
signal(SIGTERM, SIG_IGN)
signal(SIGINT, SIG_IGN)
signal(SIGHUP, SIG_IGN)
_ = fcntl(STDIN_FILENO, F_SETFL, fcntl(STDIN_FILENO, F_GETFL) | O_NONBLOCK)
let queue = kqueue()
var watched = [
    kevent(ident: UInt(parent), filter: Int16(EVFILT_PROC), flags: UInt16(EV_ADD | EV_ONESHOT), fflags: NOTE_EXIT, data: 0, udata: nil),
    kevent(ident: UInt(STDIN_FILENO), filter: Int16(EVFILT_READ), flags: UInt16(EV_ADD), fflags: 0, data: 0, udata: nil),
]
if kevent(queue, &watched, Int32(watched.count), nil, 0, nil) < 0 || kill(parent, 0) != 0 {
    _ = readInput()
    stopAll()
}
var fired = kevent()
while true {
    let count = kevent(queue, nil, 0, &fired, 1, nil)
    if count < 0, errno == EINTR { continue }
    let isOpen = readInput()
    if count < 0 || !isOpen || fired.filter == Int16(EVFILT_PROC) { stopAll() }
}
