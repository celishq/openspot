import OpenspotCore
import SwiftUI

struct HubSpotFrames: View {
    let model: SpotsModel
    let entry: SpotsModel.Entry
    let width: CGFloat

    var body: some View {
        let room = max(width - 2 * SpotTokens.hubMargin, SpotTokens.width(columns: 1))
        let sheet = sheetRect
        ScrollView(.vertical) {
            VStack(alignment: .leading, spacing: SpotTokens.hubFrameGap) {
                Button { [model] in model.endLookPick() } label: {
                    Label("Panel", systemImage: "chevron.left")
                        .font(SpotType.pageLine)
                }
                .buttonStyle(.borderless)
                .help("Show the whole panel")
                ForEach(rows(of: model.lookFrames, in: room, sheet: sheet.size), id: \.self) { row in
                    HStack(alignment: .top, spacing: SpotTokens.hubFrameGap) {
                        ForEach(row, id: \.self) { frame($0, room: room, sheet: sheet) }
                    }
                }
            }
            .padding(.horizontal, SpotTokens.hubMargin)
            .padding(.top, SpotTokens.hubTop)
            .padding(.bottom, SpotTokens.hubMargin)
            .frame(maxWidth: .infinity, alignment: .topLeading)
        }
        .scrollEdgeEffectStyle(.soft, for: .top)
    }

    private var sheetRect: CGRect {
        model.runsByID[entry.id]?.sheetRect ?? SpotTokens.sheetRect(rows: 0)
    }

    private var menuFrame: ActionMenuFrame? {
        model.lookMenu.map { ActionMenuFrame(item: .zero, menu: $0, bounds: CGRect(origin: .zero, size: SpotTokens.windowFrame.size)) }
    }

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
        return VStack(alignment: .leading, spacing: SpotTokens.pageLookWords) {
            Text(Self.title(of: frame))
                .font(SpotType.pageLine)
                .fontWeight(isPicked ? .semibold : .regular)
                .foregroundStyle(isPicked ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.secondary))
            stage(frame, sheet: sheet)
                .environment(\.spotIsShown, true)
                .frame(width: box.width, height: box.height)
                .allowsHitTesting(isPicked)
                .scaleEffect(scale, anchor: .topLeading)
                .frame(width: box.width * scale, height: box.height * scale, alignment: .topLeading)
                .padding(2 * SpotTokens.pageLookRing)
                .overlay { ring.strokeBorder(isPicked ? Color.accentColor : .clear, lineWidth: SpotTokens.pageLookRing) }
                .contentShape(ring)
                .onTapGesture { [model] in model.pickLookFrame(frame) }
        }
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
        case .sheet:
            let top = model.runsByID[entry.id]?.top ?? .plain
            ZStack(alignment: .topLeading) {
                SpotSurface(rect: sheet, radius: SpotTokens.cardRadius)
                SpotSheetView(
                    model: model, entry: entry, cardSize: model.lookSize ?? entry.size, isOpen: true, showsFill: entry.isActive, rect: sheet,
                    closeShift: nil, cardWidth: sheet.width, morph: SheetMorph(card: sheet, sheet: sheet)
                )
                .offset(x: sheet.minX, y: sheet.minY)
                if top.hasField { SpotFieldLook(query: "", word: entry.searchWord, top: top) }
            }
            .frame(width: SpotTokens.windowWidth, height: SpotTokens.windowHeight, alignment: .topLeading)
            .offset(x: -sheet.minX, y: -sheet.minY)
            .frame(width: sheet.width, height: sheet.height, alignment: .topLeading)
            .clipShape(SpotRoundShape(radius: SpotTokens.cardRadius))
            .modifier(SpotCardColours(id: entry.id))
            .modifier(SpotSkinScheme(own: SpotSkinCoat.shared.own(of: entry.id).map { $0?.lying(on: SpotSkinCoat.shared.worn) }))
            .environment(\.spotSkinSpot, entry.id)
        case .menu:
            if let menu = model.lookMenu, let frame = menuFrame {
                let rect = frame.rect(of: menu)
                ZStack(alignment: .topLeading) {
                    SpotSurface(rect: rect, radius: SpotActionMenuView.radius)
                    SpotActionMenuView(menu: menu, frame: frame, onPress: { _ in }, selection: { 0 })
                        .offset(x: rect.minX, y: rect.minY)
                }
                .offset(x: -rect.minX, y: -rect.minY)
                .frame(width: rect.width, height: rect.height, alignment: .topLeading)
                .modifier(SpotCardColours(id: entry.id))
            .modifier(SpotSkinScheme(own: SpotSkinCoat.shared.own(of: entry.id).map { $0?.lying(on: SpotSkinCoat.shared.worn) }))
                .environment(\.spotSkinSpot, entry.id)
            }
        }
    }

    static func title(of frame: LookFrame) -> String {
        switch frame {
        case .card(let size): "\(size.columns)×\(size.rows)"
        case .sheet: "Sheet"
        case .menu: "Actions ⌘K"
        }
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
