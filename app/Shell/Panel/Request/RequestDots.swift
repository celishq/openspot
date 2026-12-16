import OpenspotCore
import SwiftUI

struct RequestDots: View {
    let model: SpotsModel

    var body: some View {
        let stack = model.requests.stack
        HStack(spacing: 0) {
            ForEach(Array(stack.requests.enumerated()), id: \.element.id) { place, request in
                Button { model.showRequest(request.id) } label: {
                    Circle()
                        .fill(SpotTheme.ink.opacity(place == stack.index ? 1 : SpotTheme.requestDotDim))
                        .frame(width: SpotTokens.requestDot, height: SpotTokens.requestDot)
                        .frame(width: SpotTokens.requestDots, height: SpotTokens.requestDots)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Request \(place + 1) of \(stack.requests.count)")
                .accessibilityAddTraits(place == stack.index ? .isSelected : [])
            }
        }
        .background(SpotTheme.cornerFill, in: Capsule())
    }
}
