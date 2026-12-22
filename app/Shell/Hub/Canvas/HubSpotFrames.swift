import OpenspotCore
import SwiftUI

struct HubSpotFrames: View {
    let model: SpotsModel
    let entry: SpotsModel.Entry
    let width: CGFloat
    let incoming: LookIncoming

    var body: some View {
        let room = max(width - 2 * SpotTokens.hubMargin, SpotTokens.width(columns: 1))
        let sheet = sheetRect
        ScrollViewReader { reader in
        ScrollView(.vertical) {
            VStack(alignment: .leading, spacing: SpotTokens.hubFrameGap) {
                Button { [model] in model.endLookPick() } label: {
                    Label("Panel", systemImage: "chevron.left")
                        .font(SpotType.pageLine)
                }
                .buttonStyle(.borderless)
                .disabled(model.isLookPinned)
                .help(model.isLookPinned ? Self.pinned : "Show the whole panel")
                ForEach(rows(of: model.lookFrames, in: room, sheet: sheet.size), id: \.self) { row in
                    HStack(alignment: .top, spacing: SpotTokens.hubFrameGap) {
                        ForEach(row, id: \.self) { frame($0, room: room, sheet: sheet).zIndex(model.lookFrame == $0 ? 1 : 0) }
                    }
                    .zIndex(model.lookFrame.map(row.contains) == true ? 1 : 0)
                }
            }
            .padding(.horizontal, SpotTokens.hubMargin)
            .padding(.top, SpotTokens.hubTop)
            .padding(.bottom, SpotTokens.hubMargin)
            .frame(maxWidth: .infinity, alignment: .topLeading)
        }
        .scrollEdgeEffectStyle(.soft, for: .top)
        .onChange(of: model.lookFrame) { _, frame in
            guard let frame else { return }
            withAnimation(SpotMotion.move) { reader.scrollTo(frame) }
        }
        }
    }

    private var sheetRect: CGRect {
        model.runsByID[entry.id]?.sheetRect ?? SpotTokens.sheetRect()
    }

    private var menuFrame: ActionMenuFrame? {
        model.lookMenu.map { ActionMenuFrame(item: .zero, menu: $0, bounds: CGRect(origin: .zero, size: SpotTokens.windowFrame.size)) }
    }

    private static let pinned = "Use or cancel the picture first."

    private func frame(_ frame: LookFrame, room: CGFloat, sheet: CGRect) -> some View {
        let isPicked = model.lookFrame == frame
        let box = size(of: frame, sheet: sheet.size)
        let scale = min(1, room / max(box.width, 1))
        let radius = switch frame {
        case .card(let card): SurfaceEdge(card: card).radius
        case .sheet: SpotTokens.cardRadius
        case .menu: SpotActionMenuView.radius
        }
        let ring = SpotRoundShape(radius: radius * scale + 2 * SpotTokens.pageLookRing)
        let isLocked = !isPicked && model.isLookPinned
        let isDimmed = !isPicked && (model.isLookPinned || model.lookStudio.isAlone)
        return VStack(alignment: .leading, spacing: SpotTokens.pageLookWords) {
            Text(Self.title(of: frame))
                .font(SpotType.pageLine)
                .fontWeight(isPicked ? .semibold : .regular)
                .foregroundStyle(isPicked ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.secondary))
            stage(frame, sheet: sheet)
                .environment(\.spotIsShown, true)
                .frame(width: box.width, height: box.height)
                .allowsHitTesting(isPicked)
                .overlay(alignment: .topLeading) { CardStickerTaps(model: model, id: entry.id, frame: frame, room: CGRect(origin: .zero, size: box)) }
                .scaleEffect(scale, anchor: .topLeading)
                .frame(width: box.width * scale, height: box.height * scale, alignment: .topLeading)
                .overlay { LookDropMark(model: model, incoming: incoming, frame: frame, radius: radius * scale) }
                .padding(2 * SpotTokens.pageLookRing)
                .background {
                    if isPicked {
                        ring.strokeBorder(Color.accentColor, lineWidth: SpotTokens.pageLookRing)
                            .mask { CardStickerGap(model: model, id: entry.id, frame: frame, box: box, scale: scale) }
                            .allowsHitTesting(false)
                    }
                }
                .background {
                    Color.clear
                        .contentShape(ring)
                        .onTapGesture { [model] in model.pickLookFrame(frame) }
                }
        }
        .opacity(isDimmed ? SpotTokens.hubFrameLocked : 1)
        .id(frame)
        .help(isLocked ? Self.pinned : "")
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(entry.spot.name), \(Self.title(of: frame))")
        .accessibilityAddTraits(isPicked ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction { [model] in model.pickLookFrame(frame) }
    }

    @ViewBuilder
    private func stage(_ frame: LookFrame, sheet: CGRect) -> some View {
        switch frame {
        case .card(let size):
            SpotCardView(entry: entry, size: size, index: -1, isPressed: false, takesDrag: false, isDropTarget: false, model: model)
                .overlay { CardStickerHandles(model: model, id: entry.id, frame: frame, room: nil) }
        case .sheet:
            let top = model.runsByID[entry.id]?.top ?? .plain
            ZStack(alignment: .topLeading) {
                SpotSurface(rect: sheet, radius: SpotTokens.cardRadius)
                ZStack(alignment: .topLeading) {
                    SpotSheetView(
                        model: model, entry: entry, cardSize: model.lookSize ?? entry.size, isOpen: true, showsFill: entry.isActive, rect: sheet,
                        closeShift: nil, cardWidth: sheet.width, morph: SheetMorph(card: sheet, sheet: sheet)
                    )
                    .offset(x: sheet.minX, y: sheet.minY)
                    if top.hasField { SpotFieldLook(query: "", word: entry.searchWord, top: top) }
                }
                .frame(width: SpotTokens.windowWidth, height: SpotTokens.windowHeight, alignment: .topLeading)
                .clipShape(SpotSurfaceShape(rect: sheet, radius: SpotTokens.cardRadius))
                SpotSkinFront(rect: sheet)
                    .allowsHitTesting(false)
            }
            .frame(width: SpotTokens.windowWidth, height: SpotTokens.windowHeight, alignment: .topLeading)
            .overlay(alignment: .topLeading) { CardStickerHandles(model: model, id: entry.id, frame: .sheet, room: sheet) }
            .offset(x: -sheet.minX, y: -sheet.minY)
            .frame(width: sheet.width, height: sheet.height, alignment: .topLeading)
            .modifier(SpotCardColours(id: entry.id))
            .modifier(SpotSkinScheme(own: SpotSkinCoat.shared.own(of: entry.id)?.lying(on: SpotSkinCoat.shared.worn)))
            .environment(\.spotSkinSpot, entry.id)
        case .menu:
            if let menu = model.lookMenu, let frame = menuFrame {
                let rect = frame.rect(of: menu)
                ZStack(alignment: .topLeading) {
                    SpotSurface(rect: rect, radius: SpotActionMenuView.radius)
                    SpotActionMenuView(menu: menu, frame: frame, onPress: { _ in }, selection: { 0 })
                        .offset(x: rect.minX, y: rect.minY)
                    SpotSkinFront(rect: rect)
                        .allowsHitTesting(false)
                }
                .environment(\.spotSkinFrame, .menu)
                .overlay(alignment: .topLeading) { CardStickerHandles(model: model, id: entry.id, frame: .menu, room: rect) }
                .offset(x: -rect.minX, y: -rect.minY)
                .frame(width: rect.width, height: rect.height, alignment: .topLeading)
                .modifier(SpotCardColours(id: entry.id))
            .modifier(SpotSkinScheme(own: SpotSkinCoat.shared.own(of: entry.id)?.lying(on: SpotSkinCoat.shared.worn)))
                .environment(\.spotSkinSpot, entry.id)
            }
        }
    }

    static func title(of frame: LookFrame) -> String {
        frame.title
    }

    private func size(of frame: LookFrame, sheet: CGSize) -> CGSize {
        switch frame {
        case .card(let size): CGSize(width: SpotTokens.width(columns: size.columns), height: SpotTokens.height(rows: size.rows))
        case .sheet: sheet
        case .menu: model.lookMenu.flatMap { menu in menuFrame.map { $0.rect(of: menu).size } } ?? .zero
        }
    }

    private func rows(of frames: [LookFrame], in room: CGFloat, sheet: CGSize) -> [[LookFrame]] {
        var rows: [[LookFrame]] = []
        var used: CGFloat = 0
        for frame in frames {
            let width = min(size(of: frame, sheet: sheet).width, room) + 4 * SpotTokens.pageLookRing
            if let last = rows.indices.last, used + SpotTokens.hubFrameGap + width <= room {
                rows[last].append(frame)
                used += SpotTokens.hubFrameGap + width
            } else {
                rows.append([frame])
                used = width
            }
        }
        return rows
    }
}
