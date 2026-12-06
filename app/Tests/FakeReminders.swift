import Foundation
@testable import OpenspotCore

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
