import OpenspotCore
import SwiftUI

struct RequestFace: View {
    let model: SpotsModel
    let request: PanelRequest
    let isCurrent: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: SpotType.lineGap) {
            HStack(spacing: SpotTokens.placeGap) {
                Text(request.sender ?? PanelRequest.noSender).lineLimit(1)
                Spacer(minLength: 0)
                RequestTime(request: request, isCurrent: isCurrent)
            }
            .font(SpotType.detail)
            .modifier(SpotSecondaryText())
            Text(request.title)
                .font(SpotType.title)
                .modifier(SpotInk())
                .lineLimit(1)
                .padding(.top, SpotTokens.requestTitleGap)
            if let detail = request.detail {
                Text(detail)
                    .font(SpotType.detail)
                    .modifier(SpotSecondaryText())
                    .lineLimit(2)
            }
            Spacer(minLength: 0)
            HStack(spacing: SpotTokens.placeGap) {
                if request.isQuestion {
                    RequestButton(title: "Answer…", isStrong: true) { model.openRequest() }
                } else {
                    ForEach(request.buttons) { button in
                        RequestButton(title: button.title, isStrong: button == request.buttons.last) { model.answer(request.id, pressing: button.id) }
                    }
                }
            }
        }
        .padding(SpotTokens.padding)
        .frame(width: SpotTokens.width(columns: model.requestPlace.size.columns), height: SpotTokens.height(rows: model.requestPlace.size.rows), alignment: .topLeading)
    }
}

private struct RequestTime: View {
    let request: PanelRequest
    let isCurrent: Bool
    @Environment(\.spotIsShown) private var isShown

    var body: some View {
        if isCurrent, isShown {
            TimelineView(.periodic(from: request.asked, by: 60)) { Text(request.timeLeft(at: $0.date)).fixedSize() }
        }
    }
}

private struct RequestButton: View {
    let title: String
    let isStrong: Bool
    let action: () -> Void
    @Environment(\.spotSurfaceEdge) private var surface

    var body: some View {
        let shape = SpotRoundShape(surface.inner())
        Button(action: action) {
            Text(title)
                .font(SpotType.body.weight(.medium))
                .lineLimit(1)
                .padding(.horizontal, SpotTokens.placeGap)
                .frame(maxWidth: .infinity)
                .frame(height: SpotTokens.requestButton)
                .spotFill(isSolid: isStrong, otherwise: SpotTheme.ink.opacity(SpotTheme.selectedFill), in: shape)
                .spotHover(isOnSolid: isStrong, in: shape)
                .contentShape(shape)
        }
        .buttonStyle(.plain)
    }
}
