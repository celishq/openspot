import SwiftUI

/// What the board shows: the app whose window moves, the words under its name, and the chosen area.
final class BoardState: ObservableObject {
    /// Whether Return places a window or chooses the area of a zone.
    enum Use { case place, choose }

    @Published var area: Area?
    @Published var words = ""
    /// Whether the page that names a new zone shows in place of the board.
    @Published var naming = false
    @Published var zoneName = ""
    let icon: NSImage?
    let name: String
    let grid: PointerGrid
    let room: CGSize
    let use: Use
    let putsBack: Bool

    init(icon: NSImage?, name: String, grid: PointerGrid, use: Use = .place, putsBack: Bool) {
        self.icon = icon
        self.name = name
        self.grid = grid
        self.use = use
        self.putsBack = putsBack
        room = grid.frame.size
    }
}
