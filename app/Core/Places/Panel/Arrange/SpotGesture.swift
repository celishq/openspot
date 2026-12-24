import Foundation

public enum SpotGesture: Equatable, Sendable {
    case move(SpotDrag)
    case size(SpotResize)

    public var drag: SpotDrag? {
        if case .move(let drag) = self { drag } else { nil }
    }

    public var resize: SpotResize? {
        if case .size(let resize) = self { resize } else { nil }
    }

    public var id: String {
        switch self {
        case .move(let drag): drag.id
        case .size(let resize): resize.id
        }
    }

    var placed: (panel: PanelLayout, layout: [SpotPlacement])? {
        switch self {
        case .move(let drag): (drag.panel, drag.layout)
        case .size(let resize): (resize.panel, resize.layout)
        }
    }
}
