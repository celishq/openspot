import Darwin

struct ProcessTree {
    struct Node: Equatable {
        let id: pid_t
        let parent: pid_t
        let group: pid_t
        let start: UInt64

        init(_ info: kinfo_proc) {
            id = info.kp_proc.p_pid
            parent = info.kp_eproc.e_ppid
            group = info.kp_eproc.e_pgid
            start = UInt64(info.kp_proc.p_starttime.tv_sec) * 1_000_000 + UInt64(info.kp_proc.p_starttime.tv_usec)
        }
    }

    static let depthLimit = 64

    let nodes: [Node]

    static func node(of id: pid_t) -> Node? {
        guard id > 0 else { return nil }
        var info = kinfo_proc()
        var size = MemoryLayout<kinfo_proc>.stride
        var name: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, id]
        guard sysctl(&name, 4, &info, &size, nil, 0) == 0, size > 0, info.kp_proc.p_pid == id else { return nil }
        return Node(info)
    }

    static func line(from id: pid_t) -> [Node] {
        var line: [Node] = []
        var next = node(of: id)
        while let child = next, line.count < depthLimit {
            line.append(child)
            guard child.parent > 1, let parent = node(of: child.parent), parent.start <= child.start else { break }
            next = parent
        }
        return line
    }

    static func read() -> ProcessTree {
        var name: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_ALL, 0]
        var size = 0
        guard sysctl(&name, 4, nil, &size, nil, 0) == 0, size > 0 else { return ProcessTree(nodes: []) }
        size += size / 4
        var infos = [kinfo_proc](repeating: kinfo_proc(), count: size / MemoryLayout<kinfo_proc>.stride)
        guard sysctl(&name, 4, &infos, &size, nil, 0) == 0 else { return ProcessTree(nodes: []) }
        return ProcessTree(nodes: infos.prefix(size / MemoryLayout<kinfo_proc>.stride).map(Node.init))
    }

    func descendants(of roots: [Node]) -> [Node] {
        var children: [pid_t: [Node]] = [:]
        for node in nodes where node.id > 1 { children[node.parent, default: []].append(node) }
        var found: [Node] = []
        var seen = Set(roots.map(\.id))
        var next = roots
        while let parent = next.popLast() {
            for child in children[parent.id] ?? [] where child.start >= parent.start && seen.insert(child.id).inserted {
                found.append(child)
                next.append(child)
            }
        }
        return found
    }
}
