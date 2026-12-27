import CoreText
import SwiftUI

struct NodeFit: ViewModifier {
    let lines: Int

    func body(content: Content) -> some View {
        if #available(macOS 26.0, *) {
            return content.modifier(NodeFontFit(lines: lines))
        }
        return content.lineLimit(lines).minimumScaleFactor(SpotType.leastValueScale)
    }
}

@available(macOS 26.0, *)
private struct NodeFontFit: ViewModifier {
    let lines: Int
    @Environment(\.font) private var font
    @Environment(\.fontResolutionContext) private var context

    func body(content: Content) -> some View {
        let base = (font ?? SpotType.body).resolve(in: context).ctFont
        let faces = SpotType.fitScales.map { CTFontCreateCopyWithAttributes(base, CTFontGetSize(base) * $0, nil, nil) }
        NodeFitLayout(lines: lines, lineHeights: faces.map { CTFontGetAscent($0) + CTFontGetDescent($0) + CTFontGetLeading($0) }) {
            ForEach(faces.indices, id: \.self) { index in
                content
                    .font(Font(faces[index]))
                    .lineLimit(index == faces.count - 1 ? lines : nil)
                    .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity, alignment: .topLeading)
                    .clipped()
            }
        }
    }
}

private struct NodeFitLayout: Layout {
    let lines: Int
    let lineHeights: [CGFloat]

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        subviews[chosen(width: proposal.width, subviews)].sizeThatFits(ProposedViewSize(width: proposal.width, height: nil))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let choice = chosen(width: bounds.width, subviews)
        for (index, subview) in subviews.enumerated() {
            subview.place(at: bounds.origin, proposal: index == choice ? ProposedViewSize(bounds.size) : .zero)
        }
    }

    private func chosen(width: CGFloat?, _ subviews: Subviews) -> Int {
        let room = CGFloat(lines) + SpotType.fitLineSlack
        return zip(subviews.indices, lineHeights).first { index, line in
            subviews[index].sizeThatFits(ProposedViewSize(width: width, height: nil)).height <= line * room
        }?.0 ?? subviews.count - 1
    }
}
