import Foundation

public struct AlertStack: Equatable, Sendable {
    public static let limit = 20

    func room(columns: Int) -> CGFloat {
        alerts.map { $0.face.height(columns: columns) }.max().map { $0 + SpotTokens.rowGap } ?? 0
    }

    public private(set) var alerts: [PanelAlert] = []
    public private(set) var index = 0

    public var shown: PanelAlert? {
        alerts.indices.contains(index) ? alerts[index] : nil
    }

    mutating func add(_ alert: PanelAlert) -> Bool {
        if alerts.count == Self.limit {
            guard alert.waits, let oldest = alerts.first(where: { !$0.waits }) else { return false }
            remove([oldest.id])
        }
        let place = alert.waits ? alerts.firstIndex { !$0.waits } ?? alerts.count : alerts.count
        if !alerts.isEmpty, place <= index { index += 1 }
        alerts.insert(alert, at: place)
        return true
    }

    mutating func replace(_ alert: PanelAlert) {
        guard let place = alerts.firstIndex(where: { $0.id == alert.id }) else { return }
        guard alerts[place].waits != alert.waits else { return alerts[place] = alert }
        let isShown = place == index
        remove([alert.id])
        _ = add(alert)
        if isShown { show(alert.id) }
    }

    mutating func step(by steps: Int) {
        index = max(0, min(alerts.count - 1, index + steps))
    }

    mutating func rewind() {
        index = 0
    }

    mutating func show(_ id: PanelAlert.ID) {
        index = alerts.firstIndex { $0.id == id } ?? index
    }

    mutating func remove(_ ids: Set<PanelAlert.ID>) {
        let before = alerts.prefix(index).count { ids.contains($0.id) }
        alerts.removeAll { ids.contains($0.id) }
        index = max(0, min(alerts.count - 1, index - before))
    }
}
