import Foundation
import Observation

@MainActor
@Observable
public final class ManageLight {
    public private(set) var spot: String?
    public private(set) var cells: [PanelCell] = []

    func point(_ next: String?, cells nextCells: [PanelCell] = []) {
        if next != spot { spot = next }
        if nextCells != cells { cells = nextCells }
    }
}
