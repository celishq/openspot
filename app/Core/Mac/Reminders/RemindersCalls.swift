import Foundation

final class RemindersCalls: @unchecked Sendable {
    private let mac: (any MacReminders)?
    private let lock = NSLock()
    private var store: (any ReminderStore)?

    init(mac: (any MacReminders)?) {
        self.mac = mac
    }

    func due(days: Int, hiding hidden: [String], isInShow: Bool) -> CommandAPI.Work {
        CommandAnswer.work { try await self.reminders(isInShow).due(days: days, hiding: hidden) }
    }

    func lists(isInShow: Bool) -> CommandAPI.Work {
        CommandAnswer.work { try await self.reminders(isInShow).lists() }
    }

    func add(_ words: String, isDry: Bool, fields: ReminderFields, isInShow: Bool) -> CommandAPI.Work {
        CommandAnswer.work { try await self.reminders(isInShow).add(words, isDry: isDry, fields: fields) }
    }

    func open(in list: String, isInShow: Bool) -> CommandAPI.Work {
        CommandAnswer.work { try await self.reminders(isInShow).open(in: list) }
    }

    func remove(_ id: String, isInShow: Bool) -> CommandAPI.Work {
        CommandAnswer.work { try await self.reminders(isInShow).remove(id) }
    }

    func done(_ id: String, _ isDone: Bool, isInShow: Bool) -> CommandAPI.Work {
        CommandAnswer.work { try await self.reminders(isInShow).done(id, isDone) }
    }

    func move(_ id: String, to words: String, isDry: Bool, isAlerted: Bool, isInShow: Bool) -> CommandAPI.Work {
        CommandAnswer.work { try await self.reminders(isInShow).move(id, to: words, isDry: isDry, isAlerted: isAlerted) }
    }

    func show(_ id: String?, isInShow: Bool) -> CommandAPI.Work {
        CommandAnswer.work {
            var link = Self.app
            if let id { link = try await self.reminders(isInShow).link(of: id) }
            guard try await Mac.part(self.mac, "reminders").open(link) else { throw SpotError.failed(1, "Openspot cannot open Reminders, so it cannot show \(id ?? "your lists").") }
            return ""
        }
    }

    private static let app = URL(string: "x-apple-reminderkit://")!

    private func reminders(_ isInShow: Bool) throws -> Reminders {
        let mac = try Mac.part(mac, "reminders")
        let store = lock.withLock {
            let store = self.store ?? mac.store()
            self.store = store.access() == .allowed ? store : nil
            return store
        }
        return Reminders(store: store, isInShow: isInShow)
    }
}
