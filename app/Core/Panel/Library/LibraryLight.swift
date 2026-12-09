import Foundation
import Observation

@MainActor
@Observable
public final class LibraryLight {
    public private(set) var spot: String?
    public private(set) var cells: [PanelCell] = []
    public private(set) var changed: SpotPlacement?
    public private(set) var flashes = 0

    func point(_ next: String?, cells nextCells: [PanelCell] = []) {
        if next != spot { spot = next }
        if nextCells != cells { cells = nextCells }
    }

    func flash(_ card: SpotPlacement) {
        if card != changed { changed = card }
        flashes += 1
    }
}
