import Foundation

public enum PanelMotion: Equatable, Sendable {
    case grow(isOpen: Bool)
    case move
    case fade

    var length: TimeInterval {
        switch self {
        case .grow(let isOpen): isOpen ? MotionTokens.grow : MotionTokens.shrink
        case .move: MotionTokens.move
        case .fade: MotionTokens.fadeIn
        }
    }
}
