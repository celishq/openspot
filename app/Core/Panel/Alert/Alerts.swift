import Foundation
import Observation

@MainActor
@Observable
public final class Alerts {
    private struct Live {
        var limit: Task<Void, Error>
        var program: CheckedContinuation<AlertEnd, Never>?
    }

    static let pause: TimeInterval = 0.5
    private static let leeway: Duration = .seconds(1)

    public private(set) var stack = AlertStack()
    @ObservationIgnored weak var surface: AlertSurface?
    @ObservationIgnored private(set) var sheet: AlertSheet?
    @ObservationIgnored private var live: [PanelAlert.ID: Live] = [:]
    @ObservationIgnored private var seen = Date.distantPast
    @ObservationIgnored private let clock: RunClock

    init(clock: RunClock) {
        self.clock = clock
    }

    public var shown: PanelAlert? {
        stack.shown
    }

    public func wait(for given: PanelAlert) async -> AlertEnd {
        guard !Task.isCancelled else { return .stopped }
        guard let alert = change(to: given) ?? add(given) else { return .full }
        guard alert.waits, live[alert.id]?.program == nil else { return .shown }
        return await withTaskCancellationHandler {
            await withCheckedContinuation { live[alert.id]?.program = $0 }
        } onCancel: {
            Task { @MainActor [weak self] in self?.end(alert.id, .stopped) }
        }
    }

    public func remove(_ key: PanelAlert.Key) {
        if let alert = alert(of: key) { end(alert.id, .stopped) }
    }

    private func alert(of key: PanelAlert.Key) -> PanelAlert? {
        stack.alerts.first { $0.key == key && isLive($0.id) }
    }

    private func change(to alert: PanelAlert) -> PanelAlert? {
        guard let old = alert.key.flatMap(alert(of:)) else { return nil }
        let new = alert.taking(placeOf: old)
        if new.due != old.due {
            live[new.id]?.limit.cancel()
            live[new.id]?.limit = limit(of: new)
        }
        var next = stack
        next.replace(new)
        take(next)
        if !new.asksTheSame(as: old) { surface?.alertEnded(new.id) }
        return new
    }

    private func add(_ alert: PanelAlert) -> PanelAlert? {
        var next = stack
        guard next.add(alert) else { return nil }
        for left in stack.alerts where !next.alerts.contains(left) { live.removeValue(forKey: left.id)?.limit.cancel() }
        live[alert.id] = Live(limit: limit(of: alert))
        take(next)
        return alert
    }

    private func limit(of alert: PanelAlert) -> Task<Void, Error> {
        Task { [weak self, clock] in
            try await clock.sleep(until: alert.due, leeway: Self.leeway)
            self?.end(alert.id, .expired)
        }
    }

    func asks(_ alert: PanelAlert) -> Bool {
        isLive(alert.id) && stack.alerts.contains { $0.asksTheSame(as: alert) }
    }

    func isLive(_ id: PanelAlert.ID) -> Bool {
        live[id] != nil
    }

    func takesPress(on id: PanelAlert.ID) -> Bool {
        shown?.id == id && isLive(id) && clock.now().timeIntervalSince(seen) >= Self.pause
    }

    func rewind() {
        if stack.index > 0 { stack.rewind() }
        see()
    }

    func see() {
        seen = clock.now()
    }

    func show(_ id: PanelAlert.ID) {
        var next = stack
        next.show(id)
        take(next)
    }

    func step(by steps: Int) {
        var next = stack
        next.step(by: steps)
        take(next)
    }

    func end(_ id: PanelAlert.ID, _ end: AlertEnd) {
        guard let ended = live.removeValue(forKey: id) else { return }
        ended.limit.cancel()
        ended.program?.resume(returning: end)
        surface?.alertEnded(id)
    }

    func openSheet() -> AlertSheet? {
        guard let alert = shown, alert.opens, takesPress(on: alert.id), sheet == nil else { return nil }
        let opened = AlertSheet(alert) { [weak self] answer in await self?.take(answer, to: alert) }
        sheet = opened
        return opened
    }

    private func take(_ answer: String, to alert: PanelAlert) {
        if asks(alert) { end(alert.id, .answered(answer)) }
    }

    func closeSheet() {
        sheet = nil
        dropEnded()
    }

    func dropEnded() {
        var next = stack
        next.remove(Set(next.alerts.map(\.id).filter { !isLive($0) }))
        take(next)
    }

    private func take(_ next: AlertStack) {
        guard next != stack else { return }
        if next.shown != shown { see() }
        guard let surface else { return stack = next }
        surface.turnAlerts { stack = next }
    }
}
