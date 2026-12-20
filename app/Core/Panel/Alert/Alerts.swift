import Foundation

@MainActor
public final class Alerts {
    private struct Live {
        var limit: Task<Void, Error>
        var program: CheckedContinuation<AlertEnd, Never>?
    }

    private static let leeway: Duration = .seconds(1)

    public private(set) var queue = AlertQueue() {
        didSet { if queue != oldValue { changed() } }
    }
    var changed: () -> Void = {}
    var answered: (PanelAlert, String) -> Void = { _, _ in }
    private var live: [PanelAlert.ID: Live] = [:]
    private let clock: RunClock

    init(clock: RunClock) {
        self.clock = clock
    }

    public var pending: [PanelAlert] {
        queue.alerts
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

    func answer(_ id: PanelAlert.ID, pressing button: String, values: [String: String]) throws {
        let alert = try pending(id)
        guard alert.buttons.contains(where: { $0.id == button }) else {
            throw SpotError.failed(1, "The alert has no button \(button). Its buttons are: \(alert.buttons.map(\.id).joined(separator: ", ")).")
        }
        let names = Set(alert.fields.map(PanelAlert.name))
        if let unknown = values.keys.sorted().first(where: { !names.contains($0) }) {
            throw SpotError.failed(1, "The alert has no field \(unknown).")
        }
        if let empty = alert.fields.first(where: { $0.flag("required") == true && (values[PanelAlert.name(of: $0)] ?? "").allSatisfy(\.isWhitespace) }) {
            throw SpotError.failed(1, "Fill in \(empty.value("title") ?? PanelAlert.name(of: empty)) first.")
        }
        end(id, .answered(alert.answer(pressing: button, values: values)))
    }

    func close(_ id: PanelAlert.ID) throws {
        end(try pending(id).id, .closed)
    }

    func take(remote alerts: [PanelAlert]) {
        let keys = Set(alerts.compactMap(\.remote))
        for gone in queue.alerts where gone.remote.map({ !keys.contains($0) }) == true { end(gone.id, .stopped) }
        for alert in alerts {
            guard let old = queue.alerts.first(where: { $0.remote == alert.remote }) else {
                _ = add(alert)
                continue
            }
            let new = alert.taking(placeOf: old)
            guard new != old else { continue }
            if new.due != old.due {
                live[new.id]?.limit.cancel()
                live[new.id]?.limit = limit(of: new)
            }
            queue.replace(new)
        }
    }

    private func pending(_ id: PanelAlert.ID) throws -> PanelAlert {
        guard let alert = queue.alerts.first(where: { $0.id == id }) else {
            throw SpotError.failed(1, "No alert has the id \(id.uuidString.lowercased()). Run `openspot alert list` for the ids.")
        }
        return alert
    }

    private func alert(of key: PanelAlert.Key) -> PanelAlert? {
        queue.alerts.first { $0.key == key }
    }

    private func change(to alert: PanelAlert) -> PanelAlert? {
        guard let old = alert.key.flatMap(alert(of:)) else { return nil }
        let new = alert.taking(placeOf: old)
        if new.due != old.due {
            live[new.id]?.limit.cancel()
            live[new.id]?.limit = limit(of: new)
        }
        queue.replace(new)
        return new
    }

    private func add(_ alert: PanelAlert) -> PanelAlert? {
        var next = queue
        guard next.add(alert) else { return nil }
        for left in queue.alerts where !next.alerts.contains(left) { live.removeValue(forKey: left.id)?.limit.cancel() }
        live[alert.id] = Live(limit: limit(of: alert))
        queue = next
        return alert
    }

    private func limit(of alert: PanelAlert) -> Task<Void, Error> {
        Task { [weak self, clock] in
            try await clock.sleep(until: alert.due, leeway: Self.leeway)
            self?.end(alert.id, .expired)
        }
    }

    func end(_ id: PanelAlert.ID, _ end: AlertEnd) {
        guard let ended = live.removeValue(forKey: id) else { return }
        ended.limit.cancel()
        ended.program?.resume(returning: end)
        let alert = queue.alerts.first { $0.id == id }
        queue.remove([id])
        guard let alert, alert.remote != nil else { return }
        switch end {
        case .answered(let answer): answered(alert, answer)
        case .closed: answered(alert, "status=closed\n")
        default: break
        }
    }
}
