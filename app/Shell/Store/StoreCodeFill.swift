import OpenspotCore
import SwiftUI

struct StoreCodeFill: TextRenderer {
    struct Code: TextAttribute {}

    let fill: Color

    func draw(layout: Text.Layout, in context: inout GraphicsContext) {
        for line in layout {
            var marked: CGRect?
            for run in line {
                if run[Code.self] != nil {
                    marked = marked.map { $0.union(run.typographicBounds.rect) } ?? run.typographicBounds.rect
                } else if let rect = marked {
                    fill(rect, in: &context)
                    marked = nil
                }
            }
            if let marked { fill(marked, in: &context) }
            for run in line {
                context.draw(run)
            }
        }
    }

    private func fill(_ rect: CGRect, in context: inout GraphicsContext) {
        let shape = SpotRoundShape(radius: SpotTokens.storeCodeRadius).path(in: rect.insetBy(dx: -SpotTokens.storeCodeInset, dy: 0))
        context.fill(shape, with: .color(fill))
    }
}
