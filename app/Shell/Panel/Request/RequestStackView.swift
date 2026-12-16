import OpenspotCore
import SwiftUI

struct RequestStackView: View {
    let model: SpotsModel
    @State private var isHovered = false

    var body: some View {
        let stack = model.requests.stack
        let size = model.requestPlace.size
        let edge = SurfaceEdge(card: size)
        let shape = SpotRoundShape(edge)
        let width = SpotTokens.width(columns: size.columns)
        ZStack(alignment: .topLeading) {
            ForEach(Array(stack.requests.enumerated()), id: \.element.id) { place, request in
                let isCurrent = place == stack.index
                RequestFace(model: model, request: request, isCurrent: isCurrent)
                    .offset(x: CGFloat(place - stack.index) * width)
                    .allowsHitTesting(isCurrent)
                    .accessibilityHidden(!isCurrent)
                    .transition(.opacity)
            }
        }
        .frame(width: width, height: SpotTokens.height(rows: size.rows), alignment: .topLeading)
        .clipShape(shape)
        .environment(\.spotSurfaceEdge, edge)
        .modifier(RequestRing(model: model, shape: shape))
        .modifier(SpotGlass(shape: shape))
        .contentShape(shape)
        .onTapGesture { model.openRequest() }
        .overlay(alignment: .topLeading) {
            if let shown = stack.shown {
                SpotCornerButton(symbol: "xmark", label: "Close without an answer", corner: .leading, edge: edge) { model.closeRequest(shown.id) }
                    .spotShown(isHovered)
                    .animation(SpotMotion.fade(isShown: isHovered), value: isHovered)
                    .allowsHitTesting(isHovered)
            }
        }
        .overlay(alignment: .bottom) {
            if stack.requests.count > 1 {
                RequestDots(model: model)
                    .offset(y: SpotTokens.requestDots + SpotTokens.requestDotsGap)
                    .transition(.opacity)
            }
        }
        .onHover { isHovered = $0 }
        .modifier(SpotPointerMove { model.point(at: .requests) })
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Requests")
    }
}

private struct RequestRing: ViewModifier {
    let model: SpotsModel
    let shape: SpotRoundShape

    func body(content: Content) -> some View {
        content.modifier(SpotSelectionRing(isSelected: model.isOnRequests && model.openSheetID == nil, shape: shape))
    }
}
