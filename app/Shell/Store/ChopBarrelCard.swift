import OpenspotCore
import SwiftUI

struct ChopBarrelCard: View {
    let runs: [SignedRun]
    @State private var front: Double
    @State private var shown: Int
    @State private var dragStart: Double?
    @State private var scrollStart: Double?
    @State private var scrolled: CGFloat = 0
    @State private var scroll = ChopBarrelScroll()

    init(runs: [SignedRun]) {
        self.runs = runs
        _front = State(initialValue: ChopBarrel(count: runs.count).owner)
        _shown = State(initialValue: runs.count - 1)
    }

    var body: some View {
        let barrel = ChopBarrel(count: runs.count)
        ZStack(alignment: .topLeading) {
            ForEach(runs.indices, id: \.self) { index in
                ChopBarrelChop(author: runs[index].author, barrel: barrel, index: index, front: front)
                    .zIndex(-abs(front - Double(index)))
                    .onTapGesture { turn(to: index) }
            }
            lines(runs[shown])
                .id(shown)
                .transition(.opacity)
                .padding(.leading, SpotTokens.chopGap + SpotTokens.chopTile + SpotTokens.chopRowGap)
                .padding(.trailing, SpotTokens.chopGap)
                .frame(height: barrel.height)
                .allowsHitTesting(false)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: barrel.height)
        .background(Color.primary.opacity(SpotTheme.settingsQuieterFill), in: SpotRoundShape(radius: SpotTokens.chopTileRadius))
        .contentShape(SpotRoundShape(radius: SpotTokens.chopTileRadius))
        .gesture(drag(barrel), isEnabled: runs.count > 1)
        .focusable(runs.count > 1)
        .focusEffectDisabled()
        .onKeyPress(.upArrow) { turn(to: min(barrel.nearest(to: front) + 1, runs.count - 1)); return .handled }
        .onKeyPress(.downArrow) { turn(to: max(barrel.nearest(to: front) - 1, 0)); return .handled }
        .onContinuousHover { phase in
            guard runs.count > 1 else { return }
            switch phase {
            case .active: scroll.start(onScroll: { pull($0, in: barrel) }, onEnd: { settle(barrel) })
            case .ended: scroll.stop()
            }
        }
        .onDisappear { scroll.stop() }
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
    }

    private func drag(_ barrel: ChopBarrel) -> some Gesture {
        DragGesture(minimumDistance: SpotTokens.chopBarrelSlop)
            .onChanged { value in
                let start = dragStart ?? front
                if dragStart == nil { dragStart = start }
                move(to: barrel.front(from: start, dragged: value.translation.height), in: barrel)
            }
            .onEnded { _ in
                dragStart = nil
                turn(to: barrel.nearest(to: front))
            }
    }

    private func pull(_ distance: CGFloat, in barrel: ChopBarrel) {
        let start = scrollStart ?? front
        if scrollStart == nil { scrollStart = start }
        scrolled += distance
        move(to: barrel.front(from: start, dragged: scrolled), in: barrel)
    }

    private func settle(_ barrel: ChopBarrel) {
        scrollStart = nil
        scrolled = 0
        turn(to: barrel.nearest(to: front))
    }

    private func move(to next: Double, in barrel: ChopBarrel) {
        front = next
        show(barrel.nearest(to: next))
    }

    private func turn(to index: Int) {
        withAnimation(SpotMotion.move) { front = Double(index) }
        show(index)
    }

    private func show(_ index: Int) {
        guard shown != index else { return }
        withAnimation(SpotMotion.fade(isShown: true)) { shown = index }
    }
}
