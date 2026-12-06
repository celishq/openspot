import OpenspotCore
import SwiftUI

struct ToastView: View {
    let toast: Toast
    var toasts: Toasts?

    var body: some View {
        switch toast.note.face {
        case .view(let tree):
            NodeTree(tree: tree, pictureTimes: [:])
                .environment(\.spotSurfaceEdge, SurfaceEdge(toast: toast.size).inner(by: SpotTokens.toastPaddingY))
                .environment(\.spotNode, NodeContext(variants: [.notification]))
                .fixedSize()
                .allowsHitTesting(false)
                .padding(.horizontal, SpotTokens.toastMargin)
                .padding(.vertical, SpotTokens.toastPaddingY)
        case .message:
            HStack(spacing: SpotTokens.toastGlyphGap) {
                mark
                    .font(SpotType.toastMark(side))
                    .modifier(SpotInk())
                    .frame(width: side, height: side)
                VStack(alignment: .leading, spacing: SpotType.lineGap) {
                    line(toast.lines.title)
                        .font(SpotType.title)
                        .modifier(SpotInk())
                    if !toast.lines.detail.isEmpty {
                        line(toast.lines.detail)
                            .font(SpotType.detail)
                            .modifier(SpotSecondaryText())
                    }
                }
                if toast.note.fix == .undo {
                    ToastCountdown(toasts: toasts, lasts: toast.lasts, side: side)
                }
            }
            .padding(.leading, SpotTokens.toastIconInset)
            .padding(.trailing, toast.note.fix == .undo ? SpotTokens.toastIconInset : SpotTokens.toastMargin)
            .padding(.vertical, SpotTokens.toastPaddingY)
        }
    }

    private var side: CGFloat {
        SpotTokens.toastIconSide(hasDetail: !toast.lines.detail.isEmpty)
    }

    @ViewBuilder
    private var mark: some View {
        switch toast.mark {
        case .icon(let icon): NodeIcon(icon: icon, side: side)
        case .work: SpotWorkMark(call: nil, side: side * SpotTokens.toastSymbolScale)
        case .symbol(let name): Image(systemName: name)
        }
    }

    private func line(_ words: String) -> some View {
        MarkFill.text(words)
            .textRenderer(MarkFill(fill: SpotTheme.highlight.opacity(SpotTheme.track).color))
            .lineLimit(3)
            .fixedSize(horizontal: false, vertical: true)
    }
}
