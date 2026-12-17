import OpenspotCore
import SwiftUI

struct SpotHintLine: View {
    let model: SpotsModel
    let surfaceIsOut: Bool
    let motion: SheetMotion

    var body: some View {
        ZStack(alignment: .top) {
            if !model.isHubOpen {
                hints
            }
        }
        .modifier(FootOffset(foot: foot, motion: motion, inset: SpotTokens.halo + SpotTokens.hintPillHeight))
        .onAppear { model.followHint() }
    }

    @ViewBuilder private var hints: some View {
        ZStack(alignment: .top) {
            hint(model.waitLine.footWords ?? model.panelHint, isWorking: model.waitLine.footWords != nil, isShown: !surfaceIsOut)
                .environment(\.spotSkinSpot, LookTarget.hintID)
            hint(model.waitLine.footWords ?? sheetWords, isWorking: model.waitLine.footWords != nil, isShown: surfaceIsOut)
                .environment(\.spotSkinSpot, sheetSkin)
        }
    }

    private var foot: WindowFoot {
        let foot = model.windowFoot
        return surfaceIsOut && motion.progress == 0 ? WindowFoot(closed: foot.open, open: foot.open) : foot
    }

    private func hint(_ words: HintWords, isWorking: Bool, isShown: Bool) -> some View {
        ZStack {
            ForEach([HintCopy(words: words, isWorking: isWorking)], id: \.self) { copy in
                SpotHint(words: copy.words, activeKey: model.isMenuOpen ? ActionMenu.key : nil, isWorking: copy.isWorking, onPress: model.pressHint)
                    .transition(.opacity)
            }
        }
        .frame(width: SpotTokens.windowWidth)
        .allowsHitTesting(isShown)
        .morph(isShown ? 1 : 0, opacity: { SheetMorph.sheetOpacity(at: $0) })
    }

    private var sheetSkin: String {
        guard let open = model.openSheetID, SpotSkinCoat.shared.own(of: open) != nil else { return LookTarget.hintID }
        return open
    }

    private var sheetWords: HintWords {
        model.formRect == nil ? model.sheetHint : model.formHint
    }
}

private struct HintCopy: Hashable {
    let words: HintWords
    let isWorking: Bool
}
