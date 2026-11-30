import OpenspotCore
import SwiftUI

struct SpotItemGrid: View {
    @Environment(\.spotSurfaceEdge) private var surface
    let list: ItemList
    let selection: () -> Int
    let bottomInset: CGFloat
    let bottomFade: CGFloat
    let onRun: (SpotItem) -> Void
    let onPoint: (SpotItem) -> Void
    let onHover: (SpotItem?) -> Void
    let onDragOut: ([SpotItem]) -> Void
    @State private var reading = GridReading()
    @State private var bandChanges = 0

    private static let drawnAhead = 120

    var body: some View {
        let _ = bandChanges
        let _ = reading.land(list.landedSearches)
        let perLine = list.perLine
        let side = SpotTokens.square(perLine: perLine)
        let step = side + SpotTokens.listRowGap
        let count = list.shown.count
        let lineCount = (count + perLine - 1) / perLine
        let bandLines = SpotTokens.firstScreen(perLine: perLine) / perLine + 2
        let slots = 2 * bandLines * perLine
        let band = reading.band(lines: bandLines)
        let first = band.lowerBound * perLine
        let end = min(band.upperBound * perLine, first + slots, count)
        ScrollView(showsIndicators: false) {
            GridPlacement(perLine: perLine, side: side) {
                ForEach(0..<slots, id: \.self) { slot in
                    let index = first + (slot - first % slots + slots) % slots
                    if index < end {
                        let item = list.shown[index]
                        SpotGridCell(item: item, side: side, surface: surface)
                            .equatable()
                            .accessibilityAction { onRun(item) }
                            .layoutValue(key: CellIndex.self, value: index)
                    }
                }
            }
            .frame(width: SpotTokens.partsWidth, height: max(CGFloat(lineCount) * step - SpotTokens.listRowGap, 0), alignment: .topLeading)
            .overlay(alignment: .topLeading) { GridRing(selection: selection, count: count, perLine: perLine, side: side) }
            .contentShape(Rectangle())
            .onTapGesture { point in
                if let item = item(at: point, step: step, side: side) { onRun(item) }
            }
            .modifier(SpotPointerMove(at: { point in
                if let point, let item = item(at: point, step: step, side: side) { onPoint(item) }
            }))
            .onContinuousHover { phase in
                guard case .active(let place) = phase else { return onHover(nil) }
                onHover(item(at: place, step: step, side: side))
            }
            .simultaneousGesture(DragGesture(minimumDistance: 4).onChanged { value in
                guard !reading.isDragging, let item = item(at: value.startLocation, step: step, side: side), let file = item.file else { return }
                reading.isDragging = SpotFileDrag.begin([file], onDrop: { onDragOut([item]) }, onEnd: { reading.isDragging = false })
            }, isEnabled: list.hasFiles)
            .padding(.top, SpotTokens.padding)
            .padding(.bottom, bottomInset)
        }
        .scrollPosition(Binding(get: { reading.position }, set: { reading.position = $0 }))
        .onScrollGeometryChange(for: CGSize.self, of: { CGSize(width: $0.containerSize.height, height: $0.contentSize.height) }, action: { _, size in
            reading.viewHeight = size.width
            reading.contentHeight = size.height
        })
        .onScrollGeometryChange(for: Int.self, of: { Int(max($0.contentOffset.y - SpotTokens.padding, 0) / step) }, action: { _, lines in
            if reading.pass(lines, bandLines: bandLines) { bandChanges &+= 1 }
        })
        .onScrollPhaseChange { _, phase, context in
            if phase != .animating { reading.isMoving = false }
            guard phase == .idle else { return }
            reading.aim = context.geometry.contentOffset.y
            if reading.pass(Int(max(reading.aim - SpotTokens.padding, 0) / step), bandLines: bandLines) { bandChanges &+= 1 }
        }
        .modifier(GridFollow(selection: selection, items: list.shown, perLine: perLine, bandLines: bandLines, bottomFade: bottomFade, reading: reading, bandChanges: $bandChanges))
        .onChange(of: list.landedSearches, initial: true) {
            let ahead = list.shown.prefix(Self.drawnAhead)
            if reading.newAhead(ahead) { SpotItemIcon.prepare(ahead, size: SpotTokens.listIconSize) }
        }
    }

    private func item(at point: CGPoint, step: CGFloat, side: CGFloat) -> SpotItem? {
        guard point.x >= 0, point.y >= 0 else { return nil }
        let column = Int(point.x / step)
        let line = Int(point.y / step)
        let index = line * list.perLine + column
        guard column < list.perLine, point.x - CGFloat(column) * step <= side, point.y - CGFloat(line) * step <= side,
              list.shown.indices.contains(index) else { return nil }
        return list.shown[index]
    }
}

private struct GridPlacement: Layout {
    let perLine: Int
    let side: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        proposal.replacingUnspecifiedDimensions()
    }

    func explicitAlignment(of guide: HorizontalAlignment, in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGFloat? {
        nil
    }

    func explicitAlignment(of guide: VerticalAlignment, in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGFloat? {
        nil
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let step = side + SpotTokens.listRowGap
        for subview in subviews {
            let index = subview[CellIndex.self]
            let place = CGPoint(x: bounds.minX + CGFloat(index % perLine) * step, y: bounds.minY + CGFloat(index / perLine) * step)
            subview.place(at: place, anchor: .topLeading, proposal: ProposedViewSize(width: side, height: side))
        }
    }
}

private struct CellIndex: LayoutValueKey {
    static let defaultValue = 0
}

private struct SpotGridCell: View, Equatable {
    let item: SpotItem
    let side: CGFloat
    let surface: SurfaceEdge

    var body: some View {
        let shape = SpotRoundShape(surface.inner())
        face
            .frame(width: side, height: side)
            .background(SpotTheme.ink.opacity(SpotTheme.fill), in: shape)
            .accessibilityLabel(item.title)
            .accessibilityAddTraits(.isButton)
    }

    @ViewBuilder
    private var face: some View {
        if item.showsWords {
            SpotTileWords(item: item, side: side)
        } else {
            SpotItemIcon(item: item, size: SpotTokens.listIconSize)
                .overlay(alignment: .bottomTrailing) { SpotToneDot(tone: item.tone, side: SpotTokens.listIconSize) }
        }
    }
}

@MainActor
private final class GridReading {
    var viewHeight: CGFloat = 0
    var contentHeight: CGFloat = 0
    var aim: CGFloat = 0
    var position = ScrollPosition(edge: .top)
    var isDragging = false
    var isMoving = false
    private var built: Range<Int>?
    private var landed: Int?
    private var ahead: [String] = []

    func band(lines: Int) -> Range<Int> {
        built ?? 0..<lines
    }

    func land(_ searches: Int) {
        guard searches != landed else { return }
        landed = searches
        aim = 0
        built = nil
        position = ScrollPosition(y: 0)
    }

    func pass(_ lines: Int, bandLines: Int) -> Bool {
        guard !isMoving else { return false }
        let next = Self.band(around: lines, bandLines: bandLines)
        guard next != band(lines: bandLines) else { return false }
        built = next
        return true
    }

    func aim(from last: Int, to lines: Int, bandLines: Int) -> Bool {
        let target = Self.band(around: lines, bandLines: bandLines)
        let now = Self.band(around: last, bandLines: bandLines)
        let both = min(now.lowerBound, target.lowerBound)..<max(now.upperBound, target.upperBound)
        built = both.count <= 2 * bandLines ? both : target
        return both.count <= 2 * bandLines
    }

    private static func band(around lines: Int, bandLines: Int) -> Range<Int> {
        let first = max(lines - 1, 0)
        return first..<(first + bandLines)
    }

    func newAhead(_ rows: ArraySlice<SpotItem>) -> Bool {
        guard !rows.elementsEqual(ahead, by: { $0.run == $1 }) else { return false }
        ahead = rows.map(\.run)
        return true
    }
}

private struct GridRing: View {
    @Environment(\.spotSurfaceEdge) private var surface
    let selection: () -> Int
    let count: Int
    let perLine: Int
    let side: CGFloat

    var body: some View {
        let index = selection()
        if index < count {
            let step = side + SpotTokens.listRowGap
            Color.clear
                .frame(width: side, height: side)
                .modifier(SpotSelectionRing(
                    isSelected: true,
                    shape: SpotRoundShape(surface.inner()),
                    width: SpotTokens.thinRing,
                    marksMenu: true
                ))
                .offset(x: CGFloat(index % perLine) * step, y: CGFloat(index / perLine) * step)
                .allowsHitTesting(false)
        }
    }
}

private struct GridFollow: ViewModifier {
    private static let linesAhead = 10

    let selection: () -> Int
    let items: [SpotItem]
    let perLine: Int
    let bandLines: Int
    let bottomFade: CGFloat
    let reading: GridReading
    @Binding var bandChanges: Int

    func body(content: Content) -> some View {
        content.onChange(of: selection()) { _, index in show(index) }
    }

    private func show(_ index: Int) {
        guard items.indices.contains(index) else { return }
        let line = index / perLine * perLine
        SpotItemIcon.prepare(items[min(line, items.count)..<min(line + Self.linesAhead * perLine, items.count)], size: SpotTokens.listIconSize)
        guard reading.viewHeight > 0 else { return }
        let side = SpotTokens.square(perLine: perLine)
        let top = SpotTokens.padding + CGFloat(index / perLine) * (side + SpotTokens.listRowGap)
        let window = ScrollWindow(
            top: SpotTokens.padding,
            bottom: reading.viewHeight - bottomFade,
            viewHeight: reading.viewHeight,
            contentHeight: reading.contentHeight
        )
        let offset = window.offset(showing: top...(top + side), from: reading.aim)
        guard offset != reading.aim else { return }
        let lineAt = { (offset: CGFloat) in Int(max(offset - SpotTokens.padding, 0) / (side + SpotTokens.listRowGap)) }
        let glides = reading.aim(from: lineAt(reading.aim), to: lineAt(offset), bandLines: bandLines)
        reading.aim = offset
        reading.position.scrollTo(y: offset)
        reading.isMoving = glides
        var change = Transaction(animation: glides ? SpotMotion.move : nil)
        change.disablesAnimations = !glides
        withTransaction(change) { bandChanges &+= 1 }
    }
}
