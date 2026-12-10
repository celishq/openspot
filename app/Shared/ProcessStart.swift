import Darwin

enum ProcessStart {
    static func of(_ id: pid_t) -> UInt64 {
        ProcessTree.node(of: id)?.start ?? 0
    }
}
