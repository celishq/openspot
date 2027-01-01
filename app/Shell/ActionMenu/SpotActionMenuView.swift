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
    var onBack: () -> Void = {}
    var onMove: (Int, Int) -> Void = { _, _ in }
    var showsHandles = false
    let selection: () -> Int
    @State private var drag = SpotRowDrag<Int>()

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
                SpotMenuHead(details: head, width: SpotTokens.menuHeadWidth(in: line.width), isAlone: menu.isHeadAlone)
                    .frame(width: line.width, height: line.height, alignment: .topLeading)
                    .offset(x: line.minX - rect.minX, y: line.minY - rect.minY)
            }
            if let line = frame.fieldRect(of: menu) {
                field
                    .frame(width: line.width)
                    .offset(x: line.minX - rect.minX, y: line.minY - rect.minY)
            }
            ForEach(frame.lines(of: menu)) { placed in
                part(placed.line, in: placed.rect.size, hasIcons: hasIcons)
                    .offset(x: placed.rect.minX - rect.minX, y: placed.rect.minY - rect.minY)
            }
        }
        .frame(width: rect.width, height: rect.height, alignment: .topLeading)
        .simultaneousGesture(DragGesture(minimumDistance: SpotTokens.menuDragStart).onChanged { pull in
            let start = CGPoint(x: rect.minX + pull.startLocation.x, y: rect.minY + pull.startLocation.y)
            drag.follow(by: pull.translation.height) {
                frame.row(at: start, of: menu).flatMap { RowDrag(from: $0, step: SpotTokens.menuRow + SpotTokens.menuRowGap, rows: menu.movable) }
            }
        }.onEnded { _ in
            drag.land { if let move = $0.move { onMove(move.from, move.to) } }
        })
    }

    @ViewBuilder
    private func part(_ line: MenuLine, in size: CGSize, hasIcons: Bool) -> some View {
        switch line {
        case .search:
            EmptyView()
        case .title(let title, _):
            words(title, font: SpotType.detail)
                .frame(width: size.width, height: size.height, alignment: .bottomLeading)
        case .divider:
            SpotTheme.attachmentDivider
                .frame(width: size.width, height: size.height)
        case .miss(let text):
            words(text, font: SpotType.body)
                .frame(width: size.width, height: size.height, alignment: .leading)
        case .row(let index):
            button(menu.shown[index], at: index, hasIcons: hasIcons)
                .frame(width: size.width)
                .modifier(SpotMenuRowShift(drag: drag, index: index, showsHandle: showsHandles && menu.movable?.contains(index) == true))
        }
    }

    private func words(_ text: String, font: Font) -> some View {
        Text(text)
            .font(font)
            .lineLimit(1)
            .modifier(SpotSecondaryText())
            .padding(.horizontal, SpotTokens.menuTextInset)
    }

    private func button(_ row: ActionMenu.Row, at index: Int, hasIcons: Bool) -> some View {
        let call = act(row)
        return Button {
            onPress(index)
        } label: {
            HStack(spacing: SpotTokens.padding) {
                if hasIcons {
                    SpotItemIcon(icon: row.icon, size: SpotTokens.menuRowIcon)
                        .frame(width: SpotTokens.menuRowIcon, height: SpotTokens.menuRowIcon)
                }
                title(of: row, isRunning: call != nil)
                Spacer(minLength: 0)
                if row.children.isEmpty {
                    quiet(Text(row.mark).font(SpotType.detail))
                    if showsHandles, menu.movable?.contains(index) == true {
                        quiet(Image(systemName: "line.3.horizontal").font(SpotType.detail))
                    }
                } else {
                    quiet(Image(systemName: "chevron.right").font(SpotType.chevron))
                }
            }
            .padding(.horizontal, SpotTokens.menuTextInset)
            .frame(height: SpotTokens.menuRow)
            .spotFill(isSolid: call != nil, in: shape)
            .modifier(SpotLiveSelectionRing(isSelected: { [selection] in index == selection() }, shape: shape))
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .modifier(SpotPointerMove { onPoint(index) })
    }

    private var field: some View {
        SpotSteadyField(prompt: menu.prompt, text: menu.query, isSettled: isSettled, onSearch: onSearch, onBack: menu.asking == nil ? nil : onBack)
    }

    @ViewBuilder
    private func title(of row: ActionMenu.Row, isRunning: Bool) -> some View {
        let text = Text(menu.title(of: row, isRunning: isRunning)).font(SpotType.body).lineLimit(1)
        if row.isDestructive {
            text.foregroundStyle(SpotTheme.confirm)
        } else {
            text
        }
    }

    @ViewBuilder
    private func quiet(_ mark: some View) -> some View {
        mark.modifier(SpotSecondaryText())
    }

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.menu.rows == rhs.menu.rows && lhs.menu.head == rhs.menu.head && lhs.menu.putsFirst == rhs.menu.putsFirst
            && (lhs.menu.putsFirst ? lhs.menu.selected : -1) == (rhs.menu.putsFirst ? rhs.menu.selected : -1) && lhs.menu.shown == rhs.menu.shown && lhs.menu.query == rhs.menu.query && lhs.menu.asking == rhs.menu.asking
            && lhs.frame == rhs.frame && lhs.isSettled == rhs.isSettled && lhs.showsHandles == rhs.showsHandles
    }
}
