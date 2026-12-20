import Foundation

public struct AlertQueue: Equatable, Sendable {
    public static let limit = 20

    public private(set) var alerts: [PanelAlert] = []

    mutating func add(_ alert: PanelAlert) -> Bool {
        if alerts.count == Self.limit {
            guard alert.waits, let oldest = alerts.first(where: { !$0.waits }) else { return false }
            remove([oldest.id])
        }
        alerts.insert(alert, at: alert.waits ? alerts.firstIndex { !$0.waits } ?? alerts.count : alerts.count)
        return true
    }

    mutating func replace(_ alert: PanelAlert) {
        guard let place = alerts.firstIndex(where: { $0.id == alert.id }) else { return }
        guard alerts[place].waits != alert.waits else { return alerts[place] = alert }
        remove([alert.id])
        _ = add(alert)
    }

    mutating func remove(_ ids: Set<PanelAlert.ID>) {
        alerts.removeAll { ids.contains($0.id) }
    }
}
