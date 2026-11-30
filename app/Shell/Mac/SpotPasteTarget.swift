import AppKit
import Synchronization

enum SpotPasteTarget {
    private static let previous = Mutex<pid_t?>(nil)

    static func keep(_ app: NSRunningApplication?) {
        previous.withLock { $0 = app?.processIdentifier }
    }

    static var app: NSRunningApplication? {
        if let front = NSWorkspace.shared.frontmostApplication, front != .current { return front }
        return previous.withLock { $0 }.flatMap(NSRunningApplication.init(processIdentifier:))
    }
}
