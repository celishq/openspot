import Foundation
import Observation

@MainActor
@Observable
public final class LibraryLight {
    public private(set) var cells: [PanelCell] = []

    func point(_ nextCells: [PanelCell]) {
        if nextCells != cells { cells = nextCells }
    }
}
