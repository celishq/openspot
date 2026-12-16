import SwiftUI

/// What the board shows: the app whose window moves, the words under its name, and the chosen area.
final class BoardState: ObservableObject {
    @Published var area: Area?
    @Published var words = ""
    /// Whether the page that names a new zone shows in place of the board.
    @Published var naming = false
    @Published var zoneName = ""
    let icon: NSImage?
    let name: String
    let grid: PointerGrid
    let room: CGSize
    let purpose: Purpose

    init(icon: NSImage?, name: String, grid: PointerGrid, purpose: Purpose) {
        self.icon = icon
        self.name = name
        self.grid = grid
        self.purpose = purpose
        room = grid.frame.size
    }
}
