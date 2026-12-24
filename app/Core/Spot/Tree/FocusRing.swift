import Foundation

public struct FocusRing: Equatable, Sendable {
    public let edge: SurfaceEdge
    public let outset: CGSize
    public let hugsControl: Bool

    public init(edge: SurfaceEdge, outset: CGSize, hugsControl: Bool = false) {
        self.edge = edge
        self.outset = outset
        self.hugsControl = hugsControl
    }

    public init(around shape: SurfaceEdge, hugsControl: Bool = false) {
        let gap = SpotTokens.focusGap
        self.init(edge: SurfaceEdge(radius: shape.radius + gap), outset: CGSize(width: gap, height: gap), hugsControl: hugsControl)
    }

    public init?(style: Style, surface: SurfaceEdge) {
        guard style.drawsShape else { return nil }
        self.init(around: style.edge(on: surface))
    }

    public init(part: SpotPart, look: SpotPart.Look?, surface: SurfaceEdge) {
        let box = FocusRing(around: surface.inner())
        let row = FocusRing(edge: surface.inner(), outset: CGSize(width: SpotTokens.controlPadding, height: 0))
        if part.isTiledNumber(as: look) {
            self.init(edge: surface.inner(), outset: .zero, hugsControl: true)
        } else if part.isEditable || look == .tile {
            self = box
        } else if case .round = part.press {
            self.init(around: SurfaceEdge(radius: .infinity), hugsControl: true)
        } else if part.press != .line {
            self = row
        } else {
            switch look {
            case .chip: self.init(around: SurfaceEdge(radius: .infinity), hugsControl: true)
            case .bare: self = row
            default: self = box
            }
        }
    }
}
