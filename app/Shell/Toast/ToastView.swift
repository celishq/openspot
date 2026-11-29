import OpenspotCore
import SwiftUI

struct ToastView: View {
    let toast: Toast

    var body: some View {
        if let tree = toast.note.tree {
            NodeTree(tree: tree, pictureTimes: [:])
                .environment(\.spotSurfaceEdge, SurfaceEdge(radius: SpotTokens.toastRadius).inner(by: SpotTokens.toastPaddingY))
                .environment(\.spotNode, NodeContext(variants: [.toast]))
                .fixedSize()
                .allowsHitTesting(false)
                .padding(.horizontal, SpotTokens.toastMargin)
                .padding(.vertical, SpotTokens.toastPaddingY)
        } else {
            HStack(spacing: SpotTokens.toastGlyphGap) {
                mark
                    .font(SpotType.toastMark(side))
                    .modifier(SpotInk())
                    .frame(width: side, height: side)
                VStack(alignment: .leading, spacing: SpotType.lineGap) {
                    line(toast.title)
                        .font(SpotType.title)
                        .modifier(SpotInk())
                    if !toast.detail.isEmpty {
                        line(toast.detail)
                            .font(SpotType.detail)
                            .modifier(SpotSecondaryText())
                    }
                }
            }
            .padding(.leading, SpotTokens.toastIconInset)
            .padding(.trailing, SpotTokens.toastMargin)
            .padding(.vertical, SpotTokens.toastPaddingY)
        }
    }

    private var side: CGFloat {
        let text = toast.detail.isEmpty ? SpotType.titleLine : SpotType.titleLine + SpotType.lineGap + SpotType.detailLine
        return text + 2 * (SpotTokens.toastPaddingY - SpotTokens.toastIconInset)
    }

    @ViewBuilder
    private var mark: some View {
        if let icon = toast.icon {
            NodeIcon(icon: icon, side: side)
        } else if toast.note.kind == .work {
            SpotWorkMark(call: nil, side: side * SpotTokens.toastSymbolScale)
        } else if let symbol = toast.note.kind.symbol {
            Image(systemName: symbol)
        }
    }

    private func line(_ words: String) -> some View {
        KeyFill.text(words)
            .textRenderer(KeyFill(fill: SpotTheme.highlight.opacity(SpotTheme.track).color))
            .lineLimit(3)
            .fixedSize(horizontal: false, vertical: true)
    }
}
