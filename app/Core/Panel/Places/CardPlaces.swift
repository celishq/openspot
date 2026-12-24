import Foundation

public struct CardPlaces: Equatable, Sendable {
    public let own: [SpotPlacement]
    public let shown: [SpotPlacement]

    public init(of spots: [PanelSpot], in panel: PanelLayout, isArranging: Bool) {
        own = panel.place(spots)
        shown = isArranging ? own : panel.showing(own, rows: Dictionary(uniqueKeysWithValues: own.map { ($0.index, spots[$0.index].rows) }))
    }
}
