import SwiftUI
import OpenspotCore

struct SpotCardView: View, @MainActor Equatable {
    let entry: SpotsModel.Entry
    let size: SpotSize
    let index: Int
    let isPressed: Bool
    let takesDrag: Bool
    let isDropTarget: Bool
    let model: SpotsModel
    var onTap: (() -> Void)?

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.entry == rhs.entry && lhs.size == rhs.size && lhs.index == rhs.index && lhs.isPressed == rhs.isPressed
            && lhs.takesDrag == rhs.takesDrag && lhs.isDropTarget == rhs.isDropTarget
            && lhs.model === rhs.model
    }

    private func shape(of mark: CardMark) -> SpotRoundShape {
        SpotRoundShape(SurfaceEdge(card: size, mark: mark))
    }

    var body: some View {
        ZStack(alignment: .topLeading) { content }
            .environment(\.spotIsOnSolid, isSolid)
            .environment(\.spotViewPlace, SpotViewPlace(model: model))
            .environment(\.spotViewDates, entry.spot.viewDates)
            .frame(width: SpotTokens.width(columns: size.columns), height: SpotTokens.height(rows: size.rows), alignment: .topLeading)
            .background(shape(of: .dropFill).fill(SpotTheme.accent).opacity(dropFill))
            .modifier(CardPress(shape: shape(of: .press), isSolid: isSolid, showsPress: showsPress))
            .overlay(Color.clear.modifier(CardRing(model: model, index: index, shape: shape(of: .ring))).allowsHitTesting(false))
            .modifier(SpotGlass(shape: shape(of: .glass), isSolid: isSolid))
            .overlay { CornerMarks(model: model, entry: entry, size: size) }
            .contentShape(shape(of: .hit))
            .onTapGesture { if let onTap { onTap() } else { model.tap(entry.id) } }
            .animation(SpotMotion.fade(isShown: isSolid), value: isSolid)
            .scaleEffect(showsPress ? MotionTokens.pressedScale : 1)
            .animation(SpotMotion.press, value: showsPress)
            .modifier(SpotShake(count: { [model, entry] in model.refusals(of: entry.item?.run, in: entry.spot.id) }))
    }

    @ViewBuilder
    private var content: some View {
        if drawsOwnCard, entry.state.face.draws(on: size) {
            CardTreeView(face: entry.state.face, size: size, isPressed: showsPress, model: model, index: index, spot: entry.id)
        } else {
            words.padding(SpotTokens.padding)
        }
    }

    @ViewBuilder
    private var words: some View {
        if size == .small {
            glyph.frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if size.rows > 1 {
            tile
        } else {
            row
        }
    }

    private var drawsOwnCard: Bool {
        entry.item == nil || entry.item?.card != nil
    }

    private var showsPress: Bool {
        isPressed && Self.showsPress(of: entry)
    }

    static func showsPress(of entry: SpotsModel.Entry) -> Bool {
        entry.kind != .slider
    }

    private var dropFill: Double {
        isDropTarget ? 1 : takesDrag ? SpotTheme.dragFill : 0
    }

    private var isSolid: Bool {
        Self.isSolid(entry, takesDrag: takesDrag, isDropTarget: isDropTarget)
    }

    static func isSolid(_ entry: SpotsModel.Entry, takesDrag: Bool, isDropTarget: Bool) -> Bool {
        entry.isActive && !takesDrag && !isDropTarget
    }

    private var row: some View {
        HStack(spacing: SpotTokens.wordsGap) {
            glyph
            text
                .frame(maxWidth: .infinity, alignment: .leading)
            accessory
        }
        .padding(.trailing, -SpotTokens.cardLineReach)
        .frame(maxHeight: .infinity)
    }

    private var tile: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                glyph
                Spacer()
                accessory
            }
            Spacer(minLength: 0)
            text
        }
    }

    private var title: some View {
        Text(entry.shownState.title)
            .font(SpotType.title)
            .modifier(SpotInk())
            .lineLimit(1)
    }

    private func detail(_ text: String) -> some View {
        Text(text)
            .font(SpotType.detail)
            .modifier(SpotSecondaryText())
            .lineLimit(1)
    }

    private var text: some View {
        VStack(alignment: .leading, spacing: SpotType.lineGap) {
            title
            if entry.kind == .slider {
                slider
            } else if let subtitle = entry.shownState.subtitle {
                detail(subtitle)
            }
        }
    }

    @ViewBuilder
    private var accessory: some View {
        switch entry.kind {
        case .list where entry.spot.opensOnReturn:
            SpotCardArrow()
        case .list, .launch, .toggle, .slider:
            EmptyView()
        }
    }

    private var slider: some View {
        let low = entry.state.min ?? 0
        let high = entry.state.max ?? 100
        return Slider(
            value: Binding(get: { entry.state.level ?? low }, set: { model.setLevel(entry.id, to: $0.rounded()) }),
            in: low...high
        )
        .controlSize(.small)
        .tint(SpotTheme.highlight)
        .sliderThumbVisibility(.hidden)
    }

    @ViewBuilder
    private var glyph: some View {
        if let item = entry.item, item.icon != nil || item.color != nil {
            SpotItemPicture(item: item, size: SpotTokens.glyph)
        } else {
            SpotGlyph(entry: entry, showsDisc: SpotGlyph.showsDisc(on: size, isSolid: isSolid))
        }
    }
}

private struct CardRing: ViewModifier {
    let model: SpotsModel
    let index: Int
    let shape: SpotRoundShape

    func body(content: Content) -> some View {
        content.modifier(SpotSelectionRing(isSelected: model.selection.card == index, shape: shape))
    }
}

private struct CardPress: ViewModifier {
    let shape: SpotRoundShape
    let isSolid: Bool
    let showsPress: Bool

    func body(content: Content) -> some View {
        content
            .overlay(shape.fill((isSolid ? SpotTheme.onSolid : SpotTheme.ink).opacity(showsPress ? SpotTheme.pressFill : 0)).allowsHitTesting(false))
            .contentShape(shape)
    }
}

private struct CornerMarks: View {
    let model: SpotsModel
    let entry: SpotsModel.Entry
    let size: SpotSize
    @Environment(\.spotIsShown) private var isShown

    var body: some View {
        ZStack(alignment: .topTrailing) {
            FailureMark(model: model, entry: entry, size: size)
            WaitingMark(model: model, entry: entry, size: size)
            NewMark(model: model, entry: entry, size: size)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
        .modifier(SpotShownFade(isShown: isShown, hiddenScale: MotionTokens.hiddenScale))
    }
}

private struct FailureMark: View {
    let model: SpotsModel
    let entry: SpotsModel.Entry
    let size: SpotSize

    var body: some View {
        if let failure = model.failure(of: entry) {
            SpotCornerMark(label: .symbol("exclamationmark.triangle.fill"), size: size)
                .accessibilityLabel("Last run failed")
                .accessibilityAddTraits(.isButton)
                .modifier(SpotFailureTip(model: model, id: entry.id, text: failure))
                .onTapGesture { model.run(.failures(entry.spot.id)) }
        }
    }
}

private struct WaitingMark: View {
    let model: SpotsModel
    let entry: SpotsModel.Entry
    let size: SpotSize

    var body: some View {
        if entry.item == nil, model.waits(entry.spot.id), model.failure(of: entry) == nil {
            SpotCornerMark(label: .symbol("lock.fill"), size: size)
                .transition(.opacity)
                .allowsHitTesting(false)
                .accessibilityLabel(SpotReadiness.access.word)
        }
    }
}

private struct NewMark: View {
    let model: SpotsModel
    let entry: SpotsModel.Entry
    let size: SpotSize

    var body: some View {
        if model.isNew(entry), !model.waits(entry.spot.id), model.failure(of: entry) == nil {
            SpotCornerMark(label: .word("New"), size: size)
                .transition(.opacity)
                .allowsHitTesting(false)
                .accessibilityLabel("New")
        }
    }
}
