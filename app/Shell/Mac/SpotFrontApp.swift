import AppKit
import OpenspotCore
import Synchronization

final class SpotFrontApp: Sendable {
    private let kept = Mutex(PreviousApp<pid_t>())

    func show(over front: NSRunningApplication?) {
        kept.withLock { $0.show(over: front?.processIdentifier, own: ProcessInfo.processInfo.processIdentifier) }
    }

    var previous: NSRunningApplication? {
        kept.withLock { $0.app }.flatMap(NSRunningApplication.init(processIdentifier:))
    }

    var returnsToOwn: Bool {
        kept.withLock { $0.returnsToOwn }
    }

    var outside: NSRunningApplication? {
        if let front = NSWorkspace.shared.frontmostApplication, front != .current { return front }
        return previous
    }
}
