import Foundation

public struct AlertStack: Equatable, Sendable {
    public static let limit = 20

    var rows: Int {
        alerts.map(\.face.rows).max() ?? 0
    }

    var room: CGFloat {
        alerts.isEmpty ? 0 : SpotTokens.height(rows: rows) + SpotTokens.rowGap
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
