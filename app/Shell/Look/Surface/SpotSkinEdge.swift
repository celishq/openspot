import OpenspotCore
import SwiftUI

protocol SpotSkinEdge: Shape {
    var skinRect: CGRect? { get }
    func skinRadius(in size: CGSize) -> CGFloat
}

extension SpotRoundShape: SpotSkinEdge {
    var skinRect: CGRect? { nil }

    func skinRadius(in size: CGSize) -> CGFloat {
        edge.corner(in: CGRect(origin: .zero, size: size))
    }
}

extension SpotSurfaceShape: SpotSkinEdge {
    var skinRect: CGRect? { rect }

    func skinRadius(in size: CGSize) -> CGFloat {
        SurfaceEdge(radius: radius, inset: inset).corner(in: CGRect(origin: .zero, size: size))
    }
}

extension Capsule: SpotSkinEdge {
    var skinRect: CGRect? { nil }

    func skinRadius(in size: CGSize) -> CGFloat {
        min(size.width, size.height) / 2
    }
}
