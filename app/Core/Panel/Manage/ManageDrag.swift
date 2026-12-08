import Foundation

struct ManageDrag: Equatable {
    let id: String
    let size: SpotSize
    let isStore: Bool
    var cell: PanelCell?
}
