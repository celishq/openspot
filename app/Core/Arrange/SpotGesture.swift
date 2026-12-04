import Foundation

public enum SpotGesture: Equatable, Sendable {
    case move(SpotDrag)
    case size(SpotResize)
    case pin(SpotPin)
    case shelfSize(SizeChoice)

    public var drag: SpotDrag? {
        if case .move(let drag) = self { drag } else { nil }
    }

    public var resize: SpotResize? {
        if case .size(let resize) = self { resize } else { nil }
    }

    public var pin: SpotPin? {
        if case .pin(let pin) = self { pin } else { nil }
    }

    public var shelfResize: SizeChoice? {
        if case .shelfSize(let choice) = self { choice } else { nil }
    }

    public var id: String {
        switch self {
        case .move(let drag): drag.id
        case .size(let resize): resize.id
        case .pin(let pin): pin.id
        case .shelfSize(let choice): choice.id
        }
    }

    var placed: (panel: PanelLayout, layout: [SpotPlacement])? {
        switch self {
        case .move(let drag): (drag.panel, drag.layout)
        case .size(let resize): (resize.panel, resize.layout)
        case .pin(let pin): (pin.panel, pin.layout)
        case .shelfSize: nil
        }
    }
}
