import OpenspotCore
import SwiftUI
import UniformTypeIdentifiers

struct SpotPanelView: View {
    let model: SpotsModel
    let isSheetOpen: Bool
    let openID: String?
    let push: SheetPush?
    @Binding var dropTarget: String?

    struct Card: Identifiable {
        let id: String
        let size: SpotSize
        let motion: SpotPushedCard
        let isLifted: Bool
        let focus: CardFocus
    }

    var body: some View {
        let placements = model.placements
        let drag = model.drag
        let frame = model.panel
        let height = model.query.isEmpty ? frame.height : SpotPlacement.height(of: placements)
        let cards = placements.map { placement in
            let entry = model.visible[placement.index]
            let isLifted = drag?.id == entry.id
            let shown = isLifted ? drag.map { SpotPlacement(index: placement.index, row: $0.homeCell.row, column: $0.homeCell.column, size: placement.size) } ?? placement : placement
            return Card(
                id: entry.id,
                size: shown.size,
                motion: motion(of: placement, at: shown.rect, id: entry.id),
                isLifted: isLifted,
                focus: model.focus(ofCard: placement.index)
            )
        }
        return ZStack(alignment: .topLeading) {
            if model.isArranging {
                ZStack(alignment: .topLeading) {
                    PanelSlots(cells: model.freeCells)
                    if model.isHubOpen {
                        HubSlots(model: model)
                    }
                    landing(of: drag, in: placements)
                        .frame(width: frame.width, height: height)
                }
                .modifier(SpotPlaceDemoHide(model: model))
            }
            ForEach(Array(zip(placements, cards)), id: \.1.id) { placement, card in
                let entry = model.visible[placement.index]
                SpotPanelCard(
                    entry: entry,
                    size: card.size,
                    index: placement.index,
                    takesDrag: model.takesDrag(entry.id),
                    isDropTarget: dropTarget == entry.id,
                    model: model
                )
                .equatable()
                .simultaneousGesture(moveGesture(of: entry), including: model.isArranging ? .all : .subviews)
                .modifier(SpotEditControls(
                    model: model,
                    id: entry.id,
                    size: card.size,
                    takesOffPanel: model.arranging == .quick && !card.isLifted && model.takesOffPanel(entry),
                    sizes: model.isArranging && !card.isLifted ? model.sizes(of: entry) : [],
                    isResizing: model.resize?.id == entry.id,
                    isDragging: drag != nil
                ))
                .modifier(SpotFocusLook(focus: card.focus))
                .modifier(SpotMenuDim(model: model, index: placement.index))
                .modifier(card.motion)
                .spotShown(entry.id != openID)
                .animation(nil) { $0.spotShown(model.carried != entry.id) }
                .allowsHitTesting(entry.id != openID)
                .transition(.morphSwap)
            }
            if model.isHubOpen {
                HubArrivals(model: model)
            }
            if model.isArranging {
                HubCardFlash(flash: model.hub.session.flash)
                    .modifier(SpotPlaceDemoHide(model: model))
            }
        }
        .frame(width: frame.width, height: height, alignment: .topLeading)
        .contentShape(Rectangle())
        .modifier(SpotPointerMove(at: { model.point(at: .panel($0)) }, hover: { SpotSkinHands.shared.move(to: $0, in: model) }))
        .onDrop(of: [.fileURL], delegate: SpotPanelDrop(model: model, target: $dropTarget))
        .overlay(alignment: .topLeading) {
            if model.showsAlerts {
                let place = model.alertPlace
                AlertStackView(model: model)
                    .modifier(SpotMenuDim(model: model, index: place.index))
                    .modifier(motion(of: place, at: place.rect, id: AlertSheet.id))
                    .spotShown(openID != AlertSheet.id)
                    .allowsHitTesting(openID != AlertSheet.id)
                    .transition(.opacity)
            }
        }
    }

    private func motion(of placement: SpotPlacement, at place: CGRect, id: String) -> SpotPushedCard {
        let base = CGSize(width: place.minX, height: place.minY)
        let pushed = isSheetOpen ? push?.offset(of: placement) ?? .zero : .zero
        return SpotPushedCard(
            offset: CGSize(width: base.width + pushed.width, height: base.height + pushed.height),
            share: isSheetOpen && id != openID ? 1 : 0,
            base: base,
            push: push,
            placement: placement,
            anchor: anchor(of: placement)
        )
    }

    private func anchor(of placement: SpotPlacement) -> UnitPoint {
        guard let open = push?.open else { return .center }
        let away = placement.direction(awayFrom: open)
        return away.columns < 0 ? .trailing : away.columns > 0 ? .leading : away.rows < 0 ? .bottom : away.rows > 0 ? .top : .center
    }

    private func landing(of drag: SpotDrag?, in placements: [SpotPlacement]) -> some View {
        let placement = drag?.placement ?? placements.first { $0.index == model.selection.card }
        return SpotSurfaceShape(rect: placement?.rect ?? .zero, radius: SurfaceEdge(card: placement?.size ?? .small).radius)
            .fill(SpotTheme.ink.opacity(SpotTheme.fill))
            .spotShown(drag?.placement != nil)
            .allowsHitTesting(false)
    }

    private func moveGesture(of entry: SpotsModel.Entry) -> some Gesture {
        DragGesture(coordinateSpace: .spotWindow)
            .onChanged { value in
                var still = Transaction()
                still.tracksVelocity = false
                withTransaction(still) { model.dragSpot(entry.id, by: value.translation) }
            }
            .onEnded { model.dropSpot(by: $0.translation) }
    }
}

private struct PanelSlots: View, Equatable {
    let cells: [PanelCell]

    var body: some View {
        let shape = SpotRoundShape(SurfaceEdge(card: .small))
        ZStack(alignment: .topLeading) {
            ForEach(cells, id: \.self) { cell in
                let rect = cell.rect
                shape
                    .fill(SpotTheme.ink.opacity(SpotTheme.track))
                    .frame(width: rect.width, height: rect.height)
                    .allowsHitTesting(false)
                    .offset(x: rect.minX, y: rect.minY)
            }
        }
    }
}
