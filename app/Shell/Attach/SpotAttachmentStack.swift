import OpenspotCore
import SwiftUI

struct SpotAttachmentStack: View {
    let model: SpotsModel

    var body: some View {
        let attachments = model.attachments
        ZStack(alignment: .trailing) {
            ForEach(attachments.layout.places, id: \.chip.source) { place in
                SpotAttachmentCard(look: place.chip.look, badge: !attachments.layout.isQuiet && place.chip.showsKind && (attachments.layout.isSpread || place.depth == 0) ? place.chip.value?.kind.badge : nil, isQuiet: attachments.layout.isQuiet, isLoading: place.chip.isLoading)
                    .equatable()
                    .overlay(alignment: .bottom) {
                        SpotAttachmentDot(isOn: attachments.isOn && place.chip.source == attachments.selected)
                    }
                    .scaleEffect(place.scale)
                    .offset(x: place.x)
                    .opacity(place.opacity)
                    .zIndex(place.layer)
                    .transition(.opacity)
            }
        }
        .frame(width: SpotTokens.attachmentRow, height: SpotTokens.attachmentCard, alignment: .trailing)
        .background {
            Rectangle()
                .padding(-SpotTokens.attachmentReach)
                .opacity(MotionTokens.hiddenOpacity)
                .allowsHitTesting(false)
        }
        .compositingGroup()
        .frame(width: SpotTokens.attachmentStack(count: AttachmentStack.pile), height: SpotTokens.attachmentCard, alignment: .trailing)
        .modifier(AttachmentHide(model: model))
        .contentShape(Rectangle())
        .onTapGesture { model.pressAttachment() }
        .modifier(AttachmentHit(model: model))
        .accessibilityElement(children: .ignore)
        .modifier(SpotAttachmentLabel(model: model))
        .accessibilityAddTraits(.isButton)
    }
}

private struct AttachmentHide: ViewModifier {
    let model: SpotsModel

    func body(content: Content) -> some View {
        content.animation(model.isShown ? SpotMotion.fade(isShown: true) : nil) {
            $0.opacity(model.isAttachmentHidden ? MotionTokens.hiddenOpacity : 1)
        }
    }
}

private struct AttachmentHit: ViewModifier {
    let model: SpotsModel

    func body(content: Content) -> some View {
        content.allowsHitTesting(!model.isAttachmentHidden)
    }
}

private struct SpotAttachmentLabel: ViewModifier {
    let model: SpotsModel

    func body(content: Content) -> some View {
        content.accessibilityLabel(model.menu?.head?.label ?? "Attachments")
    }
}

private struct SpotAttachmentDot: View {
    let isOn: Bool

    var body: some View {
        Circle()
            .fill(SpotTheme.accent)
            .frame(width: SpotTokens.attachmentDot, height: SpotTokens.attachmentDot)
            .offset(y: SpotTokens.attachmentDot + SpotTokens.attachmentDotGap)
            .opacity(isOn ? 1 : MotionTokens.hiddenOpacity)
            .transaction { $0.animation = nil }
            .allowsHitTesting(false)
    }
}
