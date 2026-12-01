import OpenspotCore
import SwiftUI

struct ChopBarrelCard: View {
    let runs: [SignedRun]
    @State private var front: Double
    @State private var selected: Int
    @State private var dragStart: Double?
    @State private var showsKey = false
    @State private var showsMore = false

    init(runs: [SignedRun]) {
        self.runs = runs
        _front = State(initialValue: ChopBarrel(count: runs.count).owner)
        _selected = State(initialValue: runs.count - 1)
    }

    var body: some View {
        let barrel = ChopBarrel(count: runs.count)
        let inset = SpotTokens.chopGap + SpotTokens.chopTile + SpotTokens.chopRowGap
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .lastTextBaseline, spacing: SpotTokens.settingsValueGap) {
                ChopBarrelLines(runs: runs, barrel: barrel, part: .lead, front: front)
                Spacer(minLength: 0)
                Button(showsMore ? "Show less" : "Show more") { showsMore.toggle() }
                    .buttonStyle(.link)
                    .font(SpotType.settingsPageLine)
                    .foregroundStyle(SpotTheme.accent)
            }
            .padding(.leading, inset)
            .padding(.trailing, SpotTokens.chopGap)
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: barrel.height)
            .overlay(alignment: .topLeading) { chops(barrel) }
            if showsMore {
                VStack(alignment: .leading, spacing: SpotTokens.chopLineGap) {
                    ChopBarrelLines(runs: runs, barrel: barrel, part: .detail, front: front)
                    Text(runs.count > 1 ? "Each chop signed a run of versions. Click one, drag, or press ↑ or ↓ to see who signed which. A handle is the signer's own word, and the key proves who signed." : "A handle is the signer's own word, and the key proves who signed.")
                        .font(SpotType.settingsPageLine)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.leading, inset)
                .padding([.trailing, .bottom], SpotTokens.chopGap)
            }
        }
        .background(Color.primary.opacity(SpotTheme.settingsQuieterFill), in: SpotRoundShape(radius: SpotTokens.chopTileRadius))
        .contentShape(SpotRoundShape(radius: SpotTokens.chopTileRadius))
        .gesture(drag(barrel), isEnabled: runs.count > 1)
        .focusable(runs.count > 1)
        .focusEffectDisabled()
        .onKeyPress(.upArrow) { turn(to: min(selected + 1, runs.count - 1)); return .handled }
        .onKeyPress(.downArrow) { turn(to: max(selected - 1, 0)); return .handled }
    }

    private func chops(_ barrel: ChopBarrel) -> some View {
        let column = SpotTokens.chopGap * 2 + SpotTokens.chopTile
        return ZStack(alignment: .topLeading) {
            if runs.count > 1 {
                Color.clear
                    .frame(width: column, height: barrel.height)
                    .contentShape(Rectangle())
                    .onTapGesture { at in turn(to: at.y < barrel.height / 2 ? min(selected + 1, runs.count - 1) : max(selected - 1, 0)) }
            }
            ForEach(runs.indices, id: \.self) { index in
                ChopBarrelChop(author: runs[index].author, barrel: barrel, index: index, showsKey: showsKey && index == selected, front: front)
                    .zIndex(-abs(front - Double(index)))
                    .onTapGesture { index == selected ? flip() : turn(to: index) }
            }
        }
        .frame(width: column, height: barrel.height, alignment: .topLeading)
    }

    private func drag(_ barrel: ChopBarrel) -> some Gesture {
        DragGesture(minimumDistance: SpotTokens.chopBarrelSlop)
            .onChanged { value in
                let start = dragStart ?? front
                if dragStart == nil { dragStart = start }
                front = barrel.front(from: start, dragged: value.translation.height)
            }
            .onEnded { value in
                let start = dragStart ?? front
                dragStart = nil
                turn(to: barrel.settle(from: start, flung: value.predictedEndTranslation.height))
            }
    }

    private func flip() {
        withAnimation(SpotMotion.move) { showsKey.toggle() }
    }

    private func turn(to index: Int) {
        withAnimation(SpotMotion.move) {
            front = Double(index)
            if index != selected { showsKey = false }
        }
        selected = index
    }
}
