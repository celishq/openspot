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
    let selection: () -> Int
    @State private var drag: MenuDrag?

    static var radius: CGFloat { SurfaceEdge.sheet.inner(by: SpotTokens.padding - SpotTokens.menuPadding).radius }

    private var shape: SpotRoundShape {
        SpotRoundShape(surface.inner())
    }

    var body: some View {
        let rect = frame.rect(of: menu)
        let hasIcons = menu.shown.contains { $0.icon != nil }
        ZStack(alignment: .topLeading) {
            if let head = menu.head {
                let line = frame.headRect(of: menu)
                SpotMenuHead(details: head, width: SpotTokens.menuHeadWidth(in: line.width))
                    .frame(width: line.width, height: line.height, alignment: .topLeading)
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
            if let miss = menu.miss {
                let line = frame.rowRect(0, of: menu)
                Text(miss)
                    .font(SpotType.body)
                    .lineLimit(1)
                    .modifier(SpotSecondaryText())
                    .padding(.horizontal, SpotTokens.menuTextInset)
                    .frame(width: line.width, height: line.height, alignment: .leading)
                    .offset(x: line.minX - rect.minX, y: line.minY - rect.minY)
            }
            ForEach(Array(menu.shown.enumerated()), id: \.offset) { index, row in
                let line = frame.rowRect(index, of: menu)
                button(row, at: index, hasIcons: hasIcons)
                    .frame(width: line.width)
                    .offset(x: line.minX - rect.minX, y: line.minY - rect.minY + (drag?.offset(of: index) ?? 0))
                    .zIndex(drag?.from == index ? 1 : 0)
                    .transaction { if drag?.from == index { $0.animation = nil } }
            }
        }
        .frame(width: rect.width, height: rect.height, alignment: .topLeading)
        .simultaneousGesture(DragGesture(minimumDistance: SpotTokens.menuDragStart).onChanged { pull in
            let start = CGPoint(x: rect.minX + pull.startLocation.x, y: rect.minY + pull.startLocation.y)
            guard let from = frame.row(at: start, of: menu), let next = MenuDrag(from: from, lift: pull.translation.height, rows: menu.movable) else { return }
            if next.to == drag?.to {
                drag = next
            } else {
                withAnimation(SpotMotion.move) { drag = next }
            }
        }.onEnded { _ in
            guard let done = drag else { return }
            drag = nil
            if done.to != done.from { onMove(done.from, done.to) }
        })
    }

    private func button(_ row: ActionMenu.Row, at index: Int, hasIcons: Bool) -> some View {
        let call = act(row)
        let isConfirming = call == nil && menu.confirming != nil && row.action?.id == menu.confirming
        return Button {
            onPress(index)
        } label: {
            HStack(spacing: SpotTokens.padding) {
                if hasIcons {
                    SpotItemIcon(picture: row.icon, size: SpotTokens.menuRowIcon)
                        .frame(width: SpotTokens.menuRowIcon, height: SpotTokens.menuRowIcon)
                }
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
        lhs.menu.rows == rhs.menu.rows && lhs.menu.head == rhs.menu.head && lhs.menu.putsFirst == rhs.menu.putsFirst
            && (lhs.menu.putsFirst ? lhs.menu.selected : -1) == (rhs.menu.putsFirst ? rhs.menu.selected : -1) && lhs.menu.shown == rhs.menu.shown && lhs.menu.query == rhs.menu.query
            && lhs.menu.confirming == rhs.menu.confirming && lhs.frame == rhs.frame && lhs.isSettled == rhs.isSettled
    }
}
