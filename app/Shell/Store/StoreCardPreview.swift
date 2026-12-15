import OpenspotCore
import SwiftUI

struct StoreCardPreview: View {
    let spot: Spot
    let face: ViewTree
    let size: SpotSize
    var scale: CGFloat?
    var state: SpotState?
    let pictureTimes: [String: Double]
    let isOnPanel: Bool

    init(spot: Spot, face: ViewTree, size: SpotSize, scale: CGFloat? = nil, state: SpotState? = nil, pictureTimes: [String: Double] = [:], isOnPanel: Bool = false) {
        self.spot = spot
        self.face = face
        self.size = size
        self.scale = scale
        self.state = state
        self.pictureTimes = pictureTimes
        self.isOnPanel = isOnPanel
    }

    init(spot: Spot, card: SampleCard, scale: CGFloat?) {
        self.init(spot: spot, face: card.state.face, size: card.size, scale: scale, state: card.state)
    }

    var body: some View {
        let frame = CGSize(width: SpotTokens.width(columns: size.columns), height: SpotTokens.height(rows: size.rows))
        let shape = SpotRoundShape(radius: SurfaceEdge(card: size).radius)
        let isDrawn = face.draws(on: size)
        content(isDrawn: isDrawn)
            .environment(\.spotIsOnSolid, isSolid)
            .padding(SpotTokens.cardPadding(for: size, isDrawn: isDrawn))
            .frame(width: frame.width, height: frame.height)
            .background(SpotTheme.ink.opacity(isSolid ? 0 : SpotTheme.fill), in: shape)
            .modifier(CardSurface(shape: shape, isSolid: isSolid, isOnPanel: isOnPanel))
            .environment(\.spotIsShown, true)
            .scaleEffect(scale(of: frame))
            .frame(width: frame.width * scale(of: frame), height: frame.height * scale(of: frame))
            .allowsHitTesting(false)
            .task(id: spot.id) {
                for view in spot.views.values { await SpotViews.shared.load(view) }
            }
    }

    private var isSolid: Bool {
        state?.isActive == true
    }

    private func scale(of frame: CGSize) -> CGFloat {
        scale ?? min(1, SpotTokens.storePreviewWidth / frame.width, SpotTokens.storePreviewHeight / frame.height)
    }

    @ViewBuilder
    private func content(isDrawn: Bool) -> some View {
        if isDrawn {
            CardTreeView(face: face, size: size, spot: spot.id, pictureTimes: pictureTimes)
        } else if size == .small {
            glyph.frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if size.rows > 1 {
            VStack(alignment: .leading, spacing: 0) {
                glyph
                Spacer(minLength: 0)
                words
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            HStack(spacing: SpotTokens.wordsGap) {
                glyph
                words.frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxHeight: .infinity)
        }
    }

    private var glyph: some View {
        SpotGlyph(entry: SpotsModel.Entry(spot: spot, run: nil), showsDisc: SpotGlyph.showsDisc(on: size, isSolid: isSolid))
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: SpotType.lineGap) {
            Text(state?.title ?? spot.name)
                .font(SpotType.title)
                .lineLimit(1)
                .modifier(SpotInk())
            if let subtitle = state?.subtitle ?? spot.subtitle {
                Text(subtitle)
                    .font(SpotType.detail)
                    .modifier(SpotSecondaryText())
                    .lineLimit(1)
            }
        }
    }
}

private struct CardSurface: ViewModifier {
    let shape: SpotRoundShape
    let isSolid: Bool
    let isOnPanel: Bool

    func body(content: Content) -> some View {
        if isOnPanel {
            content.modifier(SpotGlass(shape: shape, isSolid: isSolid))
        } else {
            content.modifier(SpotFlat(shape: shape, isSolid: isSolid))
        }
    }
}
