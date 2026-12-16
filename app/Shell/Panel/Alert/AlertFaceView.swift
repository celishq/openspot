import OpenspotCore
import SwiftUI

struct AlertFaceView: View {
    let model: SpotsModel
    let alert: PanelAlert
    let isCurrent: Bool

    private var showsKeys: Bool {
        isCurrent && model.isOnAlerts && model.openSheetID == nil
    }

    var body: some View {
        let place = model.alertPlace
        VStack(spacing: 0) {
            CardTreeView(face: alert.face.tree, size: place.size, host: AlertHost(model: model, id: alert.id))
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .padding(.horizontal, alert.face.inset.width)
                .padding(.top, alert.face.inset.height)
                .padding(.bottom, showsButtons ? 0 : alert.face.inset.height)
            if showsButtons {
                HStack(spacing: SpotTokens.placeGap) {
                    ForEach(alert.buttons) { button in
                        AlertButton(title: button.title, key: button.key, isStrong: button.isMain, showsKey: showsKeys, isNarrow: alert.buttons.count > 2) { model.pressAlert(alert.id, button: button.id) }
                    }
                }
                .padding([.horizontal, .bottom], SpotTokens.padding)
                .padding(.top, SpotTokens.alertGap)
            }
        }
        .frame(width: place.rect.width, height: place.rect.height)
    }

    private var showsButtons: Bool {
        alert.waits && !alert.face.isOwn
    }
}

private struct AlertButton: View {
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
                .padding(.leading, isNarrow ? SpotTokens.alertNarrowInset : SpotTokens.alertKeyRoom)
                .padding(.trailing, isNarrow && key == nil ? SpotTokens.alertNarrowInset : isNarrow ? SpotTokens.alertNarrowKeyRoom : SpotTokens.alertKeyRoom)
                .frame(maxWidth: .infinity)
                .overlay(alignment: .trailing) {
                    if let key {
                        SpotButtonKey(label: key.label)
                            .padding(.trailing, isNarrow ? SpotTokens.alertNarrowKeyInset : SpotTokens.placeGap)
                            .spotShown(showsKey)
                            .accessibilityHidden(true)
                    }
                }
                .frame(height: SpotTokens.alertButton)
                .spotFill(isSolid: isStrong, otherwise: SpotTheme.ink.opacity(SpotTheme.selectedFill), in: shape)
                .spotHover(isOnSolid: isStrong, in: shape)
                .contentShape(shape)
        }
        .buttonStyle(.plain)
    }
}
