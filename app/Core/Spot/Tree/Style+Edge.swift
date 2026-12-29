import CoreGraphics
import Foundation

extension Style {
    public func edge(on surface: SurfaceEdge) -> SurfaceEdge {
        switch corner {
        case .card: SurfaceEdge(radius: SpotTokens.cardRadius)
        case .inner: surface.inner()
        case .tile: SurfaceEdge(radius: (width?.points(of: 0) ?? SpotTokens.pageFoundTile) * SpotTokens.pageTileCorner)
        case .full: SurfaceEdge(radius: .infinity)
        case .some(.none), nil: SurfaceEdge(radius: 0)
        }
    }

    public func pressEdge(on surface: SurfaceEdge) -> SurfaceEdge {
        corner == nil && !drawsShape ? surface.inner() : edge(on: surface)
    }

    var drawsShape: Bool {
        fill.map { $0 != .transparent } == true || hasBorder
    }
}
