import OpenspotCore
import SwiftUI

struct SettingsContextMenu: View {
    let model: SpotsModel
    let orders: [ContextMenuOrder]
    let look: ListedTheme?
    let wallpaper: CGImage?
    @Binding var type: Thing.ContentType
    @State private var drag = SpotMenuDrag()

    var body: some View {
        if let order = orders.first(where: { $0.type == type }) ?? orders.first {
            Section {} header: {
                VStack(alignment: .leading, spacing: SpotTokens.pageTileGap) {
                    picker(shown: order.type)
                        .frame(maxWidth: .infinity)
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .top, spacing: SpotTokens.pageTileGap) {
                            stage(of: order)
                            list(of: order)
                        }
                        VStack(spacing: SpotTokens.pageTileGap) {
                            stage(of: order)
                            list(of: order)
                        }
                    }
                }
                .textCase(nil)
                .foregroundStyle(.primary)
            }
        }
    }

    @ViewBuilder
    private func picker(shown: Thing.ContentType) -> some View {
        let choice = Binding(get: { shown }, set: { type = $0 })
        if orders.count <= SpotTokens.settingsTypeSegments {
            SpotSegments("Kind", selection: choice, options: orders.map { ($0.type.title, $0.type) })
                .fixedSize()
        } else {
            Picker("Kind", selection: choice) {
                ForEach(orders) { Label($0.type.title, systemImage: $0.type.symbol).tag($0.type) }
            }
            .labelsHidden()
            .fixedSize()
        }
    }

    private func stage(of order: ContextMenuOrder) -> some View {
        let menu = ActionMenu.preview(of: order)
        let card = CGRect(x: 0, y: 0, width: SpotTokens.width(columns: SpotSize.wide.columns), height: SpotTokens.height(rows: 1))
        let height = SpotTokens.menuHeight(rows: menu.fullLines)
        let frame = ActionMenuFrame(item: card, height: height, bounds: CGRect(x: 0, y: 0, width: SpotTokens.menuWidth, height: card.maxY + SpotTokens.placeGap + height))
        let scene = frame.rect.union(card)
        return SettingsStage(look: look, wallpaper: wallpaper, height: scene.height + SpotTokens.settingsMenuStagePadding * 2) { _ in
            ZStack(alignment: .topLeading) {
                example(order.type, size: card.size)
                SpotActionMenuView(menu: menu, frame: frame, onPress: { _ in }, selection: { 0 })
                    .id(order.actions.map(\.id))
                    .background(Color.clear.spotGlass(in: SpotRoundShape(radius: SpotActionMenuView.radius)))
                    .offset(x: frame.rect.minX, y: frame.rect.minY)
            }
            .frame(width: scene.width, height: scene.height, alignment: .topLeading)
            .allowsHitTesting(false)
        }
        .frame(width: SpotTokens.menuWidth + SpotTokens.settingsMenuStagePadding * 2)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("The menu of \(order.type.example): \(order.actions.map(\.title).joined(separator: ", "))")
    }

    private func example(_ type: Thing.ContentType, size: CGSize) -> some View {
        let shape = SpotRoundShape(SurfaceEdge(card: .wide))
        return HStack(spacing: SpotTokens.layout.wordsGap) {
            Image(systemName: type.symbol)
                .font(SpotType.glyph)
            Text(type.example)
                .font(SpotType.title)
                .lineLimit(1)
            Spacer(minLength: 0)
        }
        .foregroundStyle(SpotTheme.glassInk)
        .padding(.horizontal, SpotTokens.padding)
        .frame(width: size.width, height: size.height)
        .background(Color.clear.spotGlass(in: shape))
    }

    private func list(of order: ContextMenuOrder) -> some View {
        let step = SpotTokens.menuRow + SpotTokens.menuRowGap
        let rows = order.actions.indices
        return VStack(alignment: .leading, spacing: SpotTokens.pageTileGap) {
            ZStack(alignment: .topLeading) {
                ForEach(Array(order.actions.enumerated()), id: \.element.id) { index, action in
                    line(action, at: index)
                        .frame(height: SpotTokens.menuRow)
                        .modifier(SpotMenuRowShift(drag: drag, index: index, showsHandle: true))
                        .offset(y: CGFloat(index) * step)
                }
            }
            .padding(SpotTokens.menuPadding)
            .frame(height: SpotTokens.menuHeight(rows: order.actions.count), alignment: .topLeading)
            .background(Color.primary.opacity(SpotTheme.settingsQuietFill), in: SpotRoundShape(radius: SpotActionMenuView.radius))
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: SpotTokens.menuDragStart).onChanged { pull in
                let from = Int((pull.startLocation.y - SpotTokens.menuPadding) / step)
                guard let next = MenuDrag(from: from, lift: pull.translation.height, rows: rows) else { return }
                drag.follow(next)
            }.onEnded { _ in
                drag.land { if $0.to != $0.from { move(from: $0.from, to: $0.to, in: order) } }
            })
            footer(of: order)
        }
        .frame(minWidth: SpotTokens.settingsMenuListMinWidth, maxWidth: .infinity)
    }

    private func line(_ action: OrderedAction, at index: Int) -> some View {
        HStack(spacing: SpotTokens.settingsValueGap) {
            Text("\(index + 1)")
                .monospacedDigit()
                .foregroundStyle(.tertiary)
            Text(action.title)
                .lineLimit(1)
            Text(action.spot)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Spacer(minLength: SpotTokens.settingsValueGap)
            Image(systemName: "line.3.horizontal")
                .foregroundStyle(.tertiary)
        }
        .font(SpotType.settingsLine)
        .padding(.horizontal, SpotTokens.menuTextInset)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityAction(named: "Move Up") { move(from: index, to: index - 1, in: order(of: action)) }
        .accessibilityAction(named: "Move Down") { move(from: index, to: index + 1, in: order(of: action)) }
    }

    private func order(of action: OrderedAction) -> ContextMenuOrder? {
        orders.first { $0.actions.contains { $0.id == action.id } }
    }

    private func footer(of order: ContextMenuOrder) -> some View {
        let line = order.sharedWith.map { "Same order as \($0.title) until you change it. " } ?? ""
        return HStack(alignment: .firstTextBaseline, spacing: SpotTokens.settingsValueGap) {
            Text("\(line)Drag an action to move it.")
                .font(SpotType.settingsLine)
                .foregroundStyle(.secondary)
                .lineLimit(SpotTokens.settingsMenuFooterLines, reservesSpace: true)
            Spacer(minLength: SpotTokens.settingsTrailingGap)
            Button("Reset Order") { model.resetActionOrder(of: order.type) }
                .controlSize(.small)
                .disabled(!order.isOwn)
        }
    }

    private func move(from: Int, to: Int, in order: ContextMenuOrder?) {
        guard let order, let ids = order.moved(from: from, to: to) else { return }
        model.orderActions(ids, of: order.type)
    }
}
