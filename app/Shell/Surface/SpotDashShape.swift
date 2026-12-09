import SwiftUI

struct SpotDashShape<Edge: InsettableShape>: Shape {
    let edge: Edge
    let width: CGFloat
    let dash: CGFloat

    func path(in rect: CGRect) -> Path {
        edge.inset(by: width / 2).path(in: rect).strokedPath(StrokeStyle(lineWidth: width, dash: [dash]))
    }
}

extension SpotColor {
    func dashedRing(of edge: some InsettableShape, width: CGFloat, dash: CGFloat) -> some View {
        clipShape(SpotDashShape(edge: edge, width: width, dash: dash))
    }
}
