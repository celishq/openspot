import Foundation
import Observation

@MainActor
@Observable
public final class Alerts {
    private struct Live {
        let limit: Task<Void, Error>
        let program: CheckedContinuation<AlertEnd, Never>?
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

    public func wait(for alert: PanelAlert) async -> AlertEnd {
        guard alert.waits else { return add(alert, for: nil) ? .shown : .full }
        return await withTaskCancellationHandler {
            await withCheckedContinuation { waiting in
                guard !Task.isCancelled else { return waiting.resume(returning: .stopped) }
                if !add(alert, for: waiting) { waiting.resume(returning: .full) }
            }
        } onCancel: {
            Task { @MainActor [weak self] in self?.end(alert.id, .stopped) }
        }
    }

    private func add(_ alert: PanelAlert, for program: CheckedContinuation<AlertEnd, Never>?) -> Bool {
        var next = stack
        guard next.add(alert) else { return false }
        for left in stack.alerts where !next.alerts.contains(left) { live.removeValue(forKey: left.id)?.limit.cancel() }
        let limit = Task { [weak self, clock] in
            try await clock.sleep(until: alert.due, leeway: Self.leeway)
            self?.end(alert.id, .expired)
        }
        live[alert.id] = Live(limit: limit, program: program)
        take(next)
        return true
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
        let opened = AlertSheet(alert) { [weak self] id, answer in await self?.end(id, .answered(answer)) }
        sheet = opened
        return opened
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
        if next.shown?.id != shown?.id { see() }
        guard let surface else { return stack = next }
        surface.turnAlerts { stack = next }
    }
}
