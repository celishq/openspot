import OpenspotCore
import SwiftUI

struct ChopBarrelCard: View {
    let runs: [SignedRun]
    @State private var front: Double
    @State private var selected: Int
    @State private var showsKey = false

    init(runs: [SignedRun]) {
        self.runs = runs
        _front = State(initialValue: ChopBarrel(count: runs.count).owner)
        _selected = State(initialValue: runs.count - 1)
    }

    var body: some View {
        let barrel = ChopBarrel(count: runs.count)
        lines(runs[selected])
            .id(selected)
            .transition(.opacity)
            .padding(.leading, SpotTokens.chopGap + SpotTokens.chopTile + SpotTokens.chopRowGap)
            .padding(.trailing, SpotTokens.chopGap)
            .frame(maxWidth: .infinity, minHeight: barrel.height, alignment: .leading)
            .background(Color.primary.opacity(SpotTheme.settingsQuieterFill), in: SpotRoundShape(radius: SpotTokens.chopTileRadius))
            .overlay(alignment: .topLeading) { chops(barrel) }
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
                    .frame(width: column, height: barrel.height + barrel.reach * 2)
                    .contentShape(Rectangle())
                    .onTapGesture { at in turn(to: at.y < barrel.reach + barrel.height / 2 ? min(selected + 1, runs.count - 1) : max(selected - 1, 0)) }
                    .offset(y: -barrel.reach)
            }
            ForEach(runs.indices, id: \.self) { index in
                ChopBarrelChop(author: runs[index].author, barrel: barrel, index: index, showsKey: showsKey && index == selected, front: front)
                    .zIndex(-abs(front - Double(index)))
                    .onTapGesture { index == selected ? flip() : turn(to: index) }
            }
        }
        .frame(width: column, height: barrel.height, alignment: .topLeading)
    }

    private func lines(_ run: SignedRun) -> some View {
        VStack(alignment: .leading, spacing: SpotTokens.chopLineGap) {
            HStack(spacing: SpotTokens.storeMarkPadding) {
                Text(run.author.name).font(SpotType.title).lineLimit(1)
                if run.isOwner {
                    Text("Owner")
                        .font(SpotType.small)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, SpotTokens.storeMarkPadding)
                        .padding(.vertical, SpotTokens.storeMarkGap)
                        .background(SpotTheme.ink.opacity(SpotTheme.hover), in: Capsule())
                }
            }
            Text(run.line)
                .font(SpotType.settingsPageLine)
                .foregroundStyle(.secondary)
                .lineLimit(SpotTokens.chopBarrelLines)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, SpotTokens.chopGap)
    }

    private func flip() {
        withAnimation(SpotMotion.move) { showsKey.toggle() }
    }

    private func turn(to index: Int) {
        guard index != selected else { return }
        withAnimation(SpotMotion.move) {
            front = Double(index)
            showsKey = false
        }
        withAnimation(SpotMotion.fade(isShown: true)) { selected = index }
    }
}
