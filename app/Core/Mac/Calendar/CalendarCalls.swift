import Foundation

final class CalendarCalls: @unchecked Sendable {
    private let mac: (any MacCalendar)?
    private let lock = NSLock()
    private var store: (any EventStore)?

    init(mac: (any MacCalendar)?) {
        self.mac = mac
    }

    func events(days: Int, hiding hidden: [String], isAll: Bool, isInShow: Bool) -> CommandAPI.Work {
        CommandAnswer.work { try await self.events(isInShow).events(days: days, hiding: hidden, isAll: isAll) }
    }

    func calendars(isInShow: Bool) -> CommandAPI.Work {
        CommandAnswer.work { try await self.events(isInShow).calendars() }
    }

    func add(_ words: String, isDry: Bool, isInShow: Bool) -> CommandAPI.Work {
        CommandAnswer.work { try await self.events(isInShow).add(words, isDry: isDry) }
    }

    func show(_ id: String, isInShow: Bool) -> CommandAPI.Work {
        CommandAnswer.work {
            let day = try await self.events(isInShow).day(of: id)
            do {
                try await Mac.part(self.mac, "calendar").show(day)
            } catch {
                throw Self.refusal(of: (error as? SpotError)?.reason ?? error.localizedDescription)
            }
            return ""
        }
    }

    private static let refusedAutomation = "(-1743)"

    private static func refusal(of said: String) -> SpotError {
        guard said.contains(refusedAutomation) else { return .failed(1, "Openspot cannot open Calendar. \(said)") }
        return .failed(1, "Openspot cannot open Calendar. Allow Openspot to control Calendar in \(MacAccess.automation.place), then try again.", fix: MacAccess.automation.pane)
    }

    private func events(_ isInShow: Bool) throws -> Events {
        let mac = try Mac.part(mac, "calendar")
        let store = lock.withLock {
            let store = self.store ?? mac.store()
            self.store = store.access() == .allowed ? store : nil
            return store
        }
        return Events(store: store, isInShow: isInShow)
    }
}
