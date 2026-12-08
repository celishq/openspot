import Foundation
import Observation

@MainActor
@Observable
public final class ManageLight {
    public private(set) var spot: String?
    public private(set) var cells: [PanelCell] = []
    public private(set) var picked: SpotPlacement?
    public private(set) var landing: [PanelCell] = []
    public private(set) var changed: SpotPlacement?

    public var landingRect: CGRect? {
        guard let first = landing.first else { return nil }
        return landing.dropFirst().reduce(SpotPlacement(index: 0, row: first.row, column: first.column, size: .small).rect) { $0.union(SpotPlacement(index: 0, row: $1.row, column: $1.column, size: .small).rect) }
    }

    func point(_ next: String?, cells nextCells: [PanelCell] = []) {
        if next != spot { spot = next }
        if nextCells != cells { cells = nextCells }
    }

    func flash(_ card: SpotPlacement?) {
        if card != changed { changed = card }
    }

    func pick(_ card: SpotPlacement?, landing nextLanding: [PanelCell] = []) {
        if card != picked { picked = card }
        if nextLanding != landing { landing = nextLanding }
    }
}
