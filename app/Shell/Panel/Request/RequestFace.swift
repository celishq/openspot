import OpenspotCore
import SwiftUI

struct RequestFace: View {
    let model: SpotsModel
    let request: PanelRequest
    let isCurrent: Bool

    private var showsKeys: Bool {
        isCurrent && model.isOnRequests && model.openSheetID == nil
    }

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
                    RequestButton(title: "Answer…", key: ActionKey(name: "return"), isStrong: true, showsKey: showsKeys) { model.openRequest() }
                } else {
                    ForEach(request.buttons) { button in
                        RequestButton(title: button.title, key: request.key(of: button.id), isStrong: button == request.buttons.last, showsKey: showsKeys, isNarrow: request.buttons.count > 2) { model.answer(request.id, pressing: button.id) }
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
    let key: ActionKey?
    let isStrong: Bool
    let showsKey: Bool
    var isNarrow = false
    let action: () -> Void
    @Environment(\.spotSurfaceEdge) private var surface

    var body: some View {
        let shape = SpotRoundShape(surface.inner())
        Button(action: action) {
            Text(title)
                .font(SpotType.body.weight(.medium))
                .lineLimit(1)
                .padding(.leading, isNarrow ? SpotTokens.requestNarrowInset : SpotTokens.requestKeyRoom)
                .padding(.trailing, isNarrow && key == nil ? SpotTokens.requestNarrowInset : isNarrow ? SpotTokens.requestNarrowKeyRoom : SpotTokens.requestKeyRoom)
                .frame(maxWidth: .infinity)
                .overlay(alignment: .trailing) {
                    if let key {
                        Text(key.label)
                            .font(SpotType.detail)
                            .modifier(SpotSecondaryText())
                            .padding(.trailing, isNarrow ? SpotTokens.requestNarrowInset : SpotTokens.placeGap)
                            .spotShown(showsKey)
                            .accessibilityHidden(true)
                    }
                }
                .frame(height: SpotTokens.requestButton)
                .spotFill(isSolid: isStrong, otherwise: SpotTheme.ink.opacity(SpotTheme.selectedFill), in: shape)
                .spotHover(isOnSolid: isStrong, in: shape)
                .contentShape(shape)
        }
        .buttonStyle(.plain)
    }
}
