import EventKit
import OpenspotCore

@MainActor
final class SpotCalendarEvents {
    private let events = SpotEventStore()
    private let reminders = SpotReminderStore()
    private var observer: NSObjectProtocol?
    private var samples: [String: CalendarSample] = [:]
    private var wait: Task<Void, Never>?
    private var names: Set<String> = []

    func hear(_ names: Set<String>, _ heard: @escaping @MainActor (AppSignal) -> Void) {
        let wanted = names.intersection([EventName.calendarChange, EventName.remindersChange])
        guard wanted != self.names else { return }
        stop()
        self.names = wanted
        samples = [:]
        guard !wanted.isEmpty else { return }
        observer = NotificationCenter.default.addObserver(forName: .EKEventStoreChanged, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.changed(heard) }
        }
        wait = Task { [weak self, events, reminders] in
            let first = await Self.samples(of: wanted, events, reminders)
            guard !Task.isCancelled else { return }
            self?.samples = first
        }
    }

    private func changed(_ heard: @escaping @MainActor (AppSignal) -> Void) {
        wait?.cancel()
        wait = Task { [weak self, events, reminders, names] in
            try? await Task.sleep(for: .seconds(1), tolerance: .seconds(1))
            guard !Task.isCancelled else { return }
            let next = await Self.samples(of: names, events, reminders)
            guard let self, !Task.isCancelled else { return }
            for (name, sample) in next.sorted(by: { $0.key < $1.key }) {
                if let event = sample.event(name, after: samples[name]) { heard(event) }
            }
            samples = next
        }
    }

    private nonisolated static func samples(of names: Set<String>, _ events: SpotEventStore, _ reminders: SpotReminderStore) async -> [String: CalendarSample] {
        await Task.detached {
            var samples: [String: CalendarSample] = [:]
            if names.contains(EventName.calendarChange) { samples[EventName.calendarChange] = events.sample() }
            if names.contains(EventName.remindersChange) { samples[EventName.remindersChange] = await reminders.sample() }
            return samples
        }.value
    }

    private func stop() {
        wait?.cancel()
        wait = nil
        if let observer { NotificationCenter.default.removeObserver(observer) }
        observer = nil
    }
}
