import Foundation
@testable import OpenspotCore

struct FakeCalendar: MacCalendar {
    var made: @Sendable () -> any EventStore = { FakeEventStore() }

    func store() -> any EventStore {
        made()
    }

    var shown: @Sendable (Date) throws -> Void = { _ in }

    func show(_ time: Date) async throws {
        try shown(time)
    }
}
