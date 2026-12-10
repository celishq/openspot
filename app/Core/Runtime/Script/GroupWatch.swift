import Foundation

final class GroupWatch: @unchecked Sendable {
    private let group: pid_t
    private let queue = DispatchQueue(label: "openspot.group")
    private var sources: [pid_t: any DispatchSourceProcess] = [:]
    private var emptied: (@Sendable () -> Void)?

    init(group: pid_t, emptied: @escaping @Sendable () -> Void) {
        self.group = group
        self.emptied = emptied
    }

    func start() {
        queue.async { [self] in check() }
    }

    func stop() {
        queue.async { [self] in
            emptied = nil
            sources.values.forEach { $0.cancel() }
            sources = [:]
        }
    }

    static func members(of group: pid_t) -> [pid_t] {
        var room = 64
        while true {
            var found = [pid_t](repeating: 0, count: room)
            let count = Int(proc_listpgrppids(group, &found, Int32(room * MemoryLayout<pid_t>.size)))
            guard count >= room else { return found.prefix(max(count, 0)).filter { $0 > 0 && isAlive($0) } }
            room *= 2
        }
    }

    private static func isAlive(_ member: pid_t) -> Bool {
        var info = proc_bsdinfo()
        return proc_pidinfo(member, PROC_PIDTBSDINFO, 0, &info, Int32(MemoryLayout<proc_bsdinfo>.size)) == Int32(MemoryLayout<proc_bsdinfo>.size)
    }

    private func check() {
        guard emptied != nil else { return }
        var members = Set(Self.members(of: group))
        while case let fresh = members.subtracting(sources.keys), !fresh.isEmpty {
            fresh.forEach(watch)
            members = Set(Self.members(of: group))
        }
        for (member, source) in sources where !members.contains(member) {
            source.cancel()
            sources[member] = nil
        }
        guard kill(-group, 0) != 0 else { return }
        let ended = emptied
        emptied = nil
        sources.values.forEach { $0.cancel() }
        sources = [:]
        ended?()
    }

    private func watch(_ member: pid_t) {
        let source = DispatchSource.makeProcessSource(identifier: member, eventMask: .exit, queue: queue)
        source.setEventHandler { [weak self] in
            guard let self else { return }
            sources.removeValue(forKey: member)?.cancel()
            check()
        }
        sources[member] = source
        source.resume()
    }
}
