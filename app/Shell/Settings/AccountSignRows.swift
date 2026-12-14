import OpenspotCore
import SwiftUI

struct AccountSignRows: PageView {
    let book: SettingsBook
    let kept: Chop
    let draft: ChopDraft
    @State private var isMoving = false

    var body: some View {
        let chop = draft.chop ?? kept
        setting("Relief", "How your mark meets the body.") {
            SpotSegments("Relief", selection: Binding(get: { chop.relief }, set: { book.keep(sign: chop.with(relief: $0)) }), options: Chop.Relief.allCases.map { ($0.rawValue.capitalized, $0) })
        }
        setting("Depth", "How strong the relief is.") {
            level(chop.depth, in: Chop.depths) { chop.with(depth: $0) }
                .disabled(chop.relief == .flat)
        }
        setting("Finish", "The light over your sign.") {
            SpotSegments("Finish", selection: Binding(get: { chop.finish }, set: { book.keep(sign: chop.with(finish: $0)) }), options: Chop.Finish.allCases.map { ($0.rawValue.capitalized, $0) })
        }
        setting("Strength", "How strong the finish is.") {
            level(chop.shine, in: Chop.shines) { chop.with(shine: $0) }
                .disabled(chop.finish == .none)
        }
    }

    private func level(_ level: Double, in range: ClosedRange<Double>, _ change: @escaping (Double) -> Chop) -> some View {
        Slider(value: Binding(get: { level }, set: { move(to: change($0)) }), in: range) { moves in
            isMoving = moves
            if !moves { end() }
        }
        .labelsHidden()
        .controlSize(.small)
        .frame(width: SpotTokens.pageFieldWidth)
    }

    private func move(to chop: Chop) {
        if isMoving {
            draft.take(chop)
        } else {
            book.keep(sign: chop)
        }
    }

    private func end() {
        if let chop = draft.chop { book.keep(sign: chop) }
        draft.end()
    }
}
