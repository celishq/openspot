import Foundation

public enum LookTab: String, CaseIterable, Identifiable, Sendable {
    case picture, material, colours, stickers, shape, spots

    public var id: Self {
        self
    }

    public var title: String {
        switch self {
        case .colours: "Colours"
        case .shape: "Shape"
        case .picture: "Picture"
        case .material: "Material"
        case .stickers: "Stickers"
        case .spots: "Spots"
        }
    }

    public var symbol: String {
        switch self {
        case .colours: "paintpalette"
        case .shape: "square.on.circle"
        case .picture: "photo"
        case .material: "drop.halffull"
        case .stickers: "face.smiling"
        case .spots: "square.grid.2x2"
        }
    }

    public static func tabs(of target: LookTarget) -> [LookTab] {
        target == .panel ? allCases : allCases.filter { $0 != .shape && $0 != .spots }
    }
}
