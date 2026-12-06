import Foundation
@testable import OpenspotCore

final class OpenedLinks: @unchecked Sendable {
    private let lock = NSLock()
    private var kept: [URL] = []

    var links: [URL] {
        lock.withLock { kept }
    }

    func add(_ link: URL) -> Bool {
        lock.withLock { kept.append(link) }
        return true
    }
}

struct FakeReminders: MacReminders {
    var opened: @Sendable (URL) -> Bool = { _ in true }
    var kept: FakeReminderStore?

    func store() -> any ReminderStore {
        kept ?? FakeReminderStore()
    }

    func open(_ link: URL) -> Bool {
        opened(link)
    }
}
