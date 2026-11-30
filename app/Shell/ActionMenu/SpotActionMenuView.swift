import OpenspotCore
import SwiftUI

struct SpotActionMenuView: View, @MainActor Equatable {
    @Environment(\.spotSurfaceEdge) private var surface
    let menu: ActionMenu
    let frame: ActionMenuFrame
    var isSettled = true
    var act: (ActionMenu.Row) -> ScriptCall? = { _ in nil }
    let onPress: (Int) -> Void
    var onPoint: (Int) -> Void = { _ in }
    var onSearch: @MainActor @Sendable (String) -> Void = { _ in }
    var onMove: (Int, Int) -> Void = { _, _ in }
    var onHead: () -> Void = {}
    let selection: () -> Int

    static var radius: CGFloat { SurfaceEdge.sheet.inner(by: SpotTokens.padding - SpotTokens.menuPadding).radius }

    private var shape: SpotRoundShape {
        SpotRoundShape(surface.inner())
    }

    var body: some View {
        let rect = frame.rect(of: menu)
        ZStack(alignment: .topLeading) {
            if let head = menu.shownHead {
                let line = frame.headRect(of: menu)
                SpotMenuHead(details: head, width: SpotTokens.menuHeadWidth(in: line.width))
                    .frame(width: line.width, height: line.height, alignment: .topLeading)
                    .modifier(SpotLiveSelectionRing(isSelected: { [isSelected = menu.isHeadSelected] in isSelected }, shape: shape))
                    .contentShape(Rectangle())
                    .onTapGesture { onHead() }
                    .offset(x: line.minX - rect.minX, y: line.minY - rect.minY)
            }
            if let line = frame.fieldRect(of: menu) {
                field
                    .frame(width: line.width)
                    .offset(x: line.minX - rect.minX, y: line.minY - rect.minY)
            }
            ForEach(menu.headers, id: \.line) { header in
                let line = frame.headerRect(header, of: menu)
                Text(header.title)
                    .font(SpotType.detail)
                    .lineLimit(1)
                    .modifier(SpotSecondaryText())
                    .padding(.horizontal, SpotTokens.menuTextInset)
                    .frame(width: line.width, height: line.height, alignment: .bottomLeading)
                    .offset(x: line.minX - rect.minX, y: line.minY - rect.minY)
            }
            ForEach(Array(menu.shown.enumerated()), id: \.offset) { index, row in
                let line = frame.rowRect(index, of: menu)
                button(row, at: index)
                    .frame(width: line.width)
                    .offset(x: line.minX - rect.minX, y: line.minY - rect.minY)
            }
        }
        .frame(width: rect.width, height: rect.height, alignment: .topLeading)
        .simultaneousGesture(DragGesture(minimumDistance: SpotTokens.menuDragStart).onEnded { drag in
            let start = CGPoint(x: rect.minX + drag.startLocation.x, y: rect.minY + drag.startLocation.y)
            let end = CGPoint(x: rect.minX + drag.location.x, y: rect.minY + drag.location.y)
            guard let from = frame.row(at: start, of: menu), let to = frame.row(at: end, of: menu), from != to else { return }
            onMove(from, to)
        })
    }

    private func button(_ row: ActionMenu.Row, at index: Int) -> some View {
        let call = act(row)
        let isConfirming = call == nil && menu.confirming != nil && row.action?.id == menu.confirming
        return Button {
            onPress(index)
        } label: {
            HStack(spacing: SpotTokens.padding) {
                title(of: row, isRunning: call != nil, isConfirming: isConfirming)
                Spacer(minLength: 0)
                if row.children.isEmpty {
                    Text(row.keyLabel)
                        .font(SpotType.detail)
                        .modifier(SpotSecondaryText())
                } else {
                    Image(systemName: "chevron.right")
                        .font(SpotType.chevron)
                        .modifier(SpotSecondaryText())
                }
            }
            .padding(.horizontal, SpotTokens.menuTextInset)
            .frame(height: SpotTokens.menuRow)
            .spotFill(isActive: call != nil, otherwise: isConfirming ? SpotTheme.confirm : .clear, in: shape)
            .modifier(SpotLiveSelectionRing(isSelected: { [selection] in index == selection() && !isConfirming }, shape: shape))
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .modifier(SpotPointerMove { onPoint(index) })
    }

    private var field: some View {
        SpotSteadyField(prompt: "Search actions", text: menu.query, isSettled: isSettled, onSearch: onSearch)
    }

    @ViewBuilder
    private func title(of row: ActionMenu.Row, isRunning: Bool, isConfirming: Bool) -> some View {
        let text = Text(menu.title(of: row, isRunning: isRunning)).font(SpotType.body).lineLimit(1)
        if isConfirming {
            text.foregroundStyle(SpotTheme.onConfirm)
        } else if row.isDestructive {
            text.foregroundStyle(SpotTheme.confirm)
        } else {
            text
        }
    }

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.menu.rows == rhs.menu.rows && lhs.menu.shownHead == rhs.menu.shownHead && lhs.menu.isHeadSelected == rhs.menu.isHeadSelected && lhs.menu.putsFirst == rhs.menu.putsFirst
            && (lhs.menu.putsFirst ? lhs.menu.selected : -1) == (rhs.menu.putsFirst ? rhs.menu.selected : -1) && lhs.menu.shown == rhs.menu.shown && lhs.menu.query == rhs.menu.query
            && lhs.menu.confirming == rhs.menu.confirming && lhs.frame == rhs.frame && lhs.isSettled == rhs.isSettled
    }
}
