import OpenspotCore
import SwiftUI

struct SpotRoundShape: InsettableShape {
    var edge: SurfaceEdge
    private var foot: SurfaceEdge?

    init(_ edge: SurfaceEdge) {
        self.edge = edge
    }

    init(top: SurfaceEdge, bottom: SurfaceEdge) {
        edge = top
        if bottom != top { foot = bottom }
    }

    init(radius: CGFloat) {
        edge = SurfaceEdge(radius: radius)
    }

    func path(in rect: CGRect) -> Path {
        if let foot {
            let (top, bottom) = (edge.corner(in: rect), foot.corner(in: rect))
            return UnevenRoundedRectangle(topLeadingRadius: top, bottomLeadingRadius: bottom, bottomTrailingRadius: bottom, topTrailingRadius: top, style: .continuous).path(in: edge.place(in: rect))
        }
        return RoundedRectangle(cornerRadius: edge.corner(in: rect), style: edge.isCircular(in: rect) ? .circular : .continuous).path(in: edge.place(in: rect))
    }

    func inset(by amount: CGFloat) -> SpotRoundShape {
        SpotRoundShape(top: edge.inset(by: amount), bottom: (foot ?? edge).inset(by: amount))
    }
}

extension EnvironmentValues {
    @Entry var spotSurfaceEdge = SurfaceEdge.sheet
}
