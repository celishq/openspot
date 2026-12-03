import AppKit
import OpenspotCore
import Synchronization

enum SpotFrontApp {
    private static let kept = Mutex(PreviousApp<pid_t>())

    static func show(over front: NSRunningApplication?) {
        kept.withLock { $0.show(over: front?.processIdentifier, own: ProcessInfo.processInfo.processIdentifier) }
    }

    static var previous: NSRunningApplication? {
        kept.withLock { $0.app }.flatMap(NSRunningApplication.init(processIdentifier:))
    }

    static var returnsToOwn: Bool {
        kept.withLock { $0.returnsToOwn }
    }

    static var outside: NSRunningApplication? {
        if let front = NSWorkspace.shared.frontmostApplication, front != .current { return front }
        return previous
    }
}
