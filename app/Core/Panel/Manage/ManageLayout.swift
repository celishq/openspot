import Foundation

public enum ManageLayout: String, CaseIterable, Sendable {
    case icon
    case list
    case gallery

    public var title: String {
        switch self {
        case .icon: "Icons"
        case .list: "List"
        case .gallery: "Gallery"
        }
    }

    public var symbol: String {
        switch self {
        case .icon: "square.grid.2x2"
        case .list: "list.bullet"
        case .gallery: "squares.below.rectangle"
        }
    }
}
