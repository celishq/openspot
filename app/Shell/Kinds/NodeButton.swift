import OpenspotCore
import SwiftUI

struct NodeButton: View {
    let node: ViewNode
    let look: SpotPart.Look?
    var style = Style()
    var label: AnyView?
    @Environment(\.spotNode) private var context
    @Environment(\.spotSurfaceEdge) private var surface

    var body: some View {
        if let part = context.host.part(of: node) {
            NodePartFrame(node: node, part: part, look: look, hasLabel: label != nil) { size in
                if let label {
                    NodePressable(action: { context.host.press(part) }) {
                        let shape = SpotRoundShape(style.pressEdge(on: surface))
                        if context.isCard {
                            label.contentShape(shape)
                        } else {
                            label
                                .spotHover(in: shape)
                                .contentShape(shape)
                        }
                    }
                } else {
                    ButtonDrawing(part: part, look: look, size: size, isCard: context.isCard, isFilled: node.isFilled(in: context.variants, part: part), call: context.call(of: part), keepsIconColumn: context.keepsIconColumn(part)) { context.host.press(part) }
                }
            }
        }
    }
}

private struct ButtonDrawing: View {
    let part: SpotPart
    let look: SpotPart.Look?
    let size: CGSize
    let isCard: Bool
    let isFilled: Bool
    let call: ScriptCall?
    let keepsIconColumn: Bool
    let onPress: () -> Void
    @Environment(\.spotSurfaceEdge) private var surface
    @Environment(\.spotIsOnSolid) private var isOnSolid

    var body: some View {
        switch part.press {
        case .round(let icon) where isCard:
            NodePressable(action: onPress) {
                NodeIcon(icon: icon, side: SpotTokens.slotButton / 2)
                    .font(SpotType.body.weight(.semibold))
                    .foregroundStyle(ink)
                    .frame(width: SpotTokens.slotButton, height: SpotTokens.slotButton)
                    .background(ink.opacity(look == .bare ? 0 : SpotTheme.chip), in: Circle())
                    .contentShape(Circle())
            }
            .help(part.label)
        case .round(let icon):
            NodeLine(part: part, size: size, call: call, keepsIconColumn: look != .bare && keepsIconColumn) {
                SpotRoundButton(
                    icon: icon,
                    label: part.label,
                    act: call,
                    size: min(size.width, size.height, SpotTokens.partMaxRound),
                    look: look == .strong ? .strong : look == .bare ? .bare : .plain,
                    action: onPress
                )
            }
            .modifier(NodeTile(isOn: look == .tile))
        case .line where isCard && isFilled:
            NodePressable(action: onPress) { cardLabel }
        case .line where isCard:
            NodePressable(action: onPress) {
                Text(part.label)
                    .font(SpotType.action)
                    .foregroundStyle(ink)
                    .padding(.horizontal, SpotTokens.slotChipPaddingX)
                    .padding(.vertical, SpotTokens.chipPaddingY)
                    .background(ink.opacity(SpotTheme.chip), in: Capsule())
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .line:
            Button(action: onPress) { sheetLabel }
                .buttonStyle(.plain)
        case .none:
            NodeWords(part: part)
        }
    }

    private var cardLabel: some View {
        let isSolid = look == .strong
        return cardTitle
            .frame(maxWidth: .infinity)
            .frame(height: SpotTokens.cardButton)
            .modifier(CardButtonFill(tone: tone, isSolid: isSolid, shape: shape))
    }

    @ViewBuilder
    private var cardTitle: some View {
        let title = words(part.label, font: SpotType.body.weight(.medium))
        if let key = part.key, SpotsModel.cardKeys.contains(key) {
            KeyedTitleLayout(inset: SpotTokens.placeGap, gap: SpotTokens.placeGap / 2) {
                title
                CardButtonKey(label: key.label, ink: tone == nil ? nil : SpotTheme.onAccent)
            }
        } else {
            title.padding(.horizontal, SpotTokens.padding)
        }
    }

    private var tone: MetricValue.Tone? {
        if case .tone(let tone) = look { return tone }
        return nil
    }

    private var ink: SpotColor {
        SpotTheme.ink(onSolid: isOnSolid)
    }

    private var shape: SpotRoundShape {
        SpotRoundShape(surface.inner())
    }

    @ViewBuilder
    private var sheetLabel: some View {
        switch look {
        case .chip:
            words(part.label, font: SpotType.action)
                .padding(.horizontal, SpotTokens.padding)
                .padding(.vertical, SpotTokens.chipPaddingY)
                .fixedSize()
                .spotFill(isSolid: call != nil, strength: SpotTheme.selectedFill, in: Capsule())
                .spotHover(isOnSolid: call != nil, in: Capsule())
                .contentShape(Capsule())
        case .bare:
            HStack {
                NodeLine(part: part, size: size, call: call, keepsIconColumn: keepsIconColumn) {}
                if part.detail == nil, let key = part.key {
                    Text(key.label).font(SpotType.detail).modifier(SpotSecondaryText())
                }
            }
            .contentShape(Rectangle())
        case .strong:
            centered(isActive: true)
        case .tone(let tone):
            keyed(words(part.label, font: SpotType.body.weight(.medium)), keyInk: SpotTheme.onAccent)
                .padding(.horizontal, SpotTokens.padding)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .foregroundStyle(SpotTheme.onAccent)
                .background(PartColor(tone: tone).colour, in: shape)
                .spotHover(isOnSolid: true, in: shape)
                .contentShape(shape)
        case .tile:
            NodeLine(part: part, size: size, call: call, keepsIconColumn: keepsIconColumn) {}
                .modifier(NodeTile(isOn: true))
                .spotHover(in: shape)
                .contentShape(shape)
        default:
            centered(isActive: call != nil)
        }
    }

    @ViewBuilder
    private func words(_ words: String, font: Font) -> some View {
        if let call, let title = call.status?.title {
            SpotShine(words: title, font: font)
        } else if let call {
            HStack(spacing: SpotTokens.placeGap / 2) {
                SpotWorkMark(call: call, side: SpotTokens.workMark)
                Text("Stop").font(font).lineLimit(1)
            }
        } else if let icon = part.icon {
            HStack(spacing: SpotTokens.placeGap / 2) {
                NodeIcon(icon: icon, side: SpotTokens.partSymbolWidth)
                if let title = part.title { Text(title).lineLimit(1) }
            }
            .font(font)
        } else {
            Text(words).font(font).lineLimit(1)
        }
    }

    @ViewBuilder
    private func keyed(_ title: some View, keyInk: SpotColor? = nil) -> some View {
        if let key = part.key {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: SpotTokens.placeGap / 2) {
                    title
                    SpotButtonKey(label: key.label, ink: keyInk)
                }
                .frame(maxWidth: .infinity)
                title.frame(maxWidth: .infinity)
            }
        } else {
            title.frame(maxWidth: .infinity)
        }
    }

    @ViewBuilder
    private func inked(_ title: some View, isActive: Bool) -> some View {
        if part.isDestructive, !isActive {
            title.foregroundStyle(SpotTheme.confirm)
        } else {
            title
        }
    }

    private func centered(isActive: Bool) -> some View {
        inked(keyed(words(part.label, font: SpotType.body.weight(.medium))), isActive: isActive)
            .padding(.horizontal, SpotTokens.padding)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .spotFill(isSolid: isActive, strength: SpotTheme.selectedFill, in: shape)
            .spotHover(isOnSolid: isActive, in: shape)
            .contentShape(shape)
    }
}

private struct CardButtonKey: View {
    let label: String
    let ink: SpotColor?
    @Environment(\.spotNode.host) private var host

    var body: some View {
        SpotButtonKey(label: label, ink: ink)
            .spotShown(host.showsCardKeys)
            .accessibilityHidden(true)
    }
}

private struct CardButtonFill: ViewModifier {
    let tone: MetricValue.Tone?
    let isSolid: Bool
    let shape: SpotRoundShape
    @Environment(\.spotIsOnSolid) private var isOnSolid

    func body(content: Content) -> some View {
        if let tone {
            content
                .foregroundStyle(SpotTheme.onAccent)
                .background(PartColor(tone: tone).colour, in: shape)
                .spotHover(isOnSolid: true, in: shape)
                .contentShape(shape)
        } else {
            content
                .spotFill(isSolid: isSolid, strength: SpotTheme.selectedFill, in: shape)
                .spotHover(isOnSolid: isSolid != isOnSolid, in: shape)
                .contentShape(shape)
        }
    }
}
