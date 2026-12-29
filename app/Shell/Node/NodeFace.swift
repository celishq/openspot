import OpenspotCore
import SwiftUI

struct NodeFace: View {
    let node: ViewNode
    let tree: ViewTree
    var isSelected = false
    var isHovered = false
    var isPressed = false
    var touch: NodeTouch?
    @Environment(\.spotNode) private var context

    var body: some View {
        let variants = context.variants
        let given = tree.states(in: variants, pressed: isPressed, hovered: isHovered, selected: isSelected)
        let style = node.style.resolved(for: given)
        let colour = tree.color(of: node.id)?.colour
        if style.isHidden != true {
            touched(looked(style, colour: colour)
                .environment(\.spotNode.variants, node.kind == .button ? given : variants)
                .modifier(NodeRing(node: node, style: style, isLive: touch != nil)))
                .padding(.horizontal, -tree.cardReach(of: node, in: variants))
                .geometryGroup()
                .layoutValue(key: NodeSlot.self, value: style)
        }
    }

    @ViewBuilder
    private func touched(_ drawn: some View) -> some View {
        if let touch {
            drawn.modifier(touch)
        } else {
            drawn
        }
    }

    private var isOnCard: Bool {
        context.variants.contains(.card)
    }

    private var isLaidOutButton: Bool {
        node.kind == .button && !node.children.isEmpty
    }

    @ViewBuilder
    private func looked(_ style: Style, colour: SpotColor?) -> some View {
        if isLaidOutButton {
            NodeButton(node: node, look: nil, style: style, label: AnyView(NodeBox(children: node.children, style: style, tree: tree).modifier(NodeLook(style: style, colour: colour))))
        } else {
            content(style, colour: colour).modifier(NodeLook(style: style, drawsFill: !BlockKind.controls.contains(node.kind), colour: colour))
        }
    }

    @ViewBuilder
    private func content(_ style: Style, colour: SpotColor?) -> some View {
        switch node.kind {
        case .box where isOnCard && tree.stack?.id == node.id: NodeStack(node: node, style: style, tree: tree)
        case .box: NodeBox(children: node.children, style: style, tree: tree)
        case .text where node.countdown != nil:
            if let countdown = node.countdown {
                if style.ink == nil, let colour {
                    SpotCountdown(countdown: countdown).foregroundStyle(colour)
                } else {
                    SpotCountdown(countdown: countdown)
                }
            }
        case .text where node.markdown != nil:
            MarkdownView(blocks: node.markdown ?? [])
                .fixedSize(horizontal: false, vertical: true)
                .foregroundStyle((style.ink == nil ? colour : nil) ?? SpotTheme.ink)
                .allowsHitTesting(false)
        case .text, .item: NodeText(title: node.title ?? node.value, detail: node.detail, tone: node.tone, icon: node.icon, colour: style.ink == nil ? colour : nil)
        case .picture where node.isMark:
            let fits = style.width != nil
            NodeIcon(icon: node.icon, side: node.naturalSize.width, pulses: style.pulses, fits: fits)
                .frame(minWidth: isOnCard || fits ? nil : SpotTokens.partSymbolWidth, maxWidth: .infinity, maxHeight: .infinity)
        case .picture: NodePicture(icon: node.icon, size: node.naturalSize, ink: style.ink.map(NodeLook.colour(of:)))
        case .toggle: NodeSwitch(node: node, look: SpotPart.Look(style: style), colour: colour)
        case .choice: NodeChoice(node: node, look: SpotPart.Look(style: style))
        case .field, .slider, .hotkey: NodeField(node: node, look: SpotPart.Look(style: style))
        case .button: NodeButton(node: node, look: SpotPart.Look(style: style))
        case .number, .series: NodeNumber(node: node, look: SpotPart.Look(style: style))
        case .items: NodeItems(size: node.naturalSize)
        default:
            if let source = node.source { NodeSpotView(id: node.id, values: node.values, source: source) }
        }
    }
}
