import EventKit
import OpenspotCore

@MainActor
final class SpotCalendarEvents {
    private let events = SpotEventStore()
    private let reminders = SpotReminderStore()
    private var observer: NSObjectProtocol?
    private var samples: [String: CalendarSample] = [:]
    private var wait: Task<Void, Never>?
    private var wanted: [String: Int] = [:]

    func hear(_ names: Set<String>, days: [String: Int], _ heard: @escaping @MainActor (AppSignal) -> Void) {
        let wanted = days.filter { names.contains($0.key) }
        guard wanted != self.wanted else { return }
        stop()
        self.wanted = wanted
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
        wait = Task { [weak self, events, reminders, wanted] in
            try? await Task.sleep(for: .seconds(1), tolerance: .seconds(1))
            guard !Task.isCancelled else { return }
            let next = await Self.samples(of: wanted, events, reminders)
            guard let self, !Task.isCancelled else { return }
            for (name, sample) in next.sorted(by: { $0.key < $1.key }) {
                if let event = sample.event(name, after: samples[name]) { heard(event) }
            }
            samples = next
        }
    }

    private nonisolated static func samples(of wanted: [String: Int], _ events: SpotEventStore, _ reminders: SpotReminderStore) async -> [String: CalendarSample] {
        await Task.detached {
            var samples: [String: CalendarSample] = [:]
            if let days = wanted[EventName.calendarChange] { samples[EventName.calendarChange] = events.sample(days: days) }
            if let days = wanted[EventName.remindersChange] { samples[EventName.remindersChange] = await reminders.sample(days: days) }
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
