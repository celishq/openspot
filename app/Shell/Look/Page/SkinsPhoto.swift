import AppKit
import OpenspotCore
import SwiftUI

struct SkinsPhoto: View {
    let shelf: ThemeShelf
    let picture: SpotSkinPicture?
    let columns: Int
    let card: CGSize?
    var isOpen = false
    var shape: CGSize = Skin.square
    @State private var start: CGRect?
    @State private var isHeld = false
    @State private var isOver = false
    @State private var pointer = CGPoint.zero
    @State private var monitor: Any?

    private static let space = "skins-photo"
    private static let sides: [(side: CGVector, place: FrameResizePosition)] = [
        (CGVector(dx: -1, dy: 0), .leading), (CGVector(dx: 1, dy: 0), .trailing), (CGVector(dx: 0, dy: -1), .top), (CGVector(dx: 0, dy: 1), .bottom),
        (CGVector(dx: -1, dy: -1), .topLeading), (CGVector(dx: 1, dy: -1), .topTrailing), (CGVector(dx: -1, dy: 1), .bottomLeading), (CGVector(dx: 1, dy: 1), .bottomTrailing)
    ]
    private static let room = CGSize(width: SpotTokens.lookPhotoWidth, height: SpotTokens.lookPhotoHeight)
    private static let inner = CGSize(width: room.width - 2 * SpotTokens.skinsFrameMargin, height: room.height - 2 * SpotTokens.skinsFrameMargin)

    private var frame: SkinFrame? {
        guard var skin = shelf.skin.map({ isOpen ? $0.withOpenPart : $0 }), let picture else { return nil }
        if card != nil { skin.lay = .panel }
        return SkinFrame(skin: skin, box: SkinFrame.box(aspect: picture.facts.aspect, in: Self.inner), panel: card ?? SpotSkinPanel.size(columns: columns), card: shape, facts: picture.facts)
    }

    var body: some View {
        Group {
            if let picture, let frame {
                photo(picture, frame: frame)
            } else {
                SpotTheme.ink.opacity(SpotTheme.fill)
                    .clipShape(SpotRoundShape(SurfaceEdge(radius: SpotTokens.skinsPhotoCorner)))
            }
        }
        .frame(width: Self.room.width, height: Self.room.height)
    }

    private func photo(_ picture: SpotSkinPicture, frame: SkinFrame) -> some View {
        let rect = frame.rect, edge = SpotRoundShape(SurfaceEdge(radius: SpotTokens.skinsFrameCorner))
        let photoEdge = SpotRoundShape(SurfaceEdge(radius: SpotTokens.skinsPhotoCorner))
        return ZStack(alignment: .topLeading) {
            SpotSkinPhoto(picture: picture).frame(width: frame.box.width, height: frame.box.height).clipShape(photoEdge)
            SpotTheme.skinVeil.opacity(isHeld ? SpotTheme.skinVeilHeld : SpotTheme.skinVeilIdle)
                .mask {
                    ZStack(alignment: .topLeading) {
                        Rectangle()
                        edge.frame(width: rect.width, height: rect.height).offset(x: rect.minX, y: rect.minY).blendMode(.destinationOut)
                    }
                    .compositingGroup()
                }
                .clipShape(photoEdge)
                .contentShape(Rectangle())
                .onTapGesture(coordinateSpace: .local) { point in edit { $0.move(to: point) } }
            Color.clear.frame(width: rect.width, height: rect.height).contentShape(Rectangle())
                .overlay { if isHeld { thirds(rect.size) } }
                .overlay(edge.stroke(SpotTheme.skinInk, lineWidth: SpotTokens.skinsFrameLine).shadow(color: SpotTheme.skinWordsShadow, radius: SpotTokens.skinsFrameShadow))
                .pointerStyle(isHeld ? .grabActive : .grabIdle)
                .gesture(DragGesture(minimumDistance: 1, coordinateSpace: .named(Self.space)).onChanged { drag in
                    let start = hold(rect)
                    edit { $0.move(to: CGPoint(x: start.midX + drag.translation.width, y: start.midY + drag.translation.height)) }
                }.onEnded { _ in letGo() })
                .offset(x: rect.minX, y: rect.minY)
            ForEach(Self.sides.indices, id: \.self) { grip(Self.sides[$0].side, Self.sides[$0].place, frame) }
        }
        .frame(width: frame.box.width, height: frame.box.height, alignment: .topLeading)
        .coordinateSpace(.named(Self.space))
        .onContinuousHover { phase in
            if case .active(let point) = phase {
                pointer = point
                if !isOver { isOver = true }
            } else {
                isOver = false
            }
        }
        .simultaneousGesture(MagnifyGesture().onChanged { pinch in
            let start = hold(rect)
            edit { $0.zoom(to: start.width / pinch.magnification, about: CGPoint(x: start.midX, y: start.midY)) }
        }.onEnded { _ in letGo() })
        .simultaneousGesture(TapGesture(count: 2).onEnded { edit { $0.reset() } })
        .onChange(of: isOver) { listen(isOver) }
        .onDisappear { listen(false) }
        .accessibilityLabel("Visible part of the photo")
    }

    private func thirds(_ size: CGSize) -> some View {
        Path { path in
            for share in [1.0 / 3, 1 - 1.0 / 3] {
                path.move(to: CGPoint(x: size.width * share, y: 0))
                path.addLine(to: CGPoint(x: size.width * share, y: size.height))
                path.move(to: CGPoint(x: 0, y: size.height * share))
                path.addLine(to: CGPoint(x: size.width, y: size.height * share))
            }
        }
        .stroke(SpotTheme.skinInk.opacity(SpotTheme.skinGuide), lineWidth: SpotTokens.skinsFrameGuide)
    }

    private func grip(_ side: CGVector, _ place: FrameResizePosition, _ frame: SkinFrame) -> some View {
        let rect = frame.rect, isCorner = side.dx != 0 && side.dy != 0
        let long = { (length: CGFloat) in max(length - SpotTokens.skinsFrameCornerGrip, SpotTokens.skinsFrameLeastEdge) }
        let width = isCorner ? SpotTokens.skinsFrameCornerGrip : side.dx != 0 ? SpotTokens.skinsFrameEdgeGrip : long(rect.width)
        let height = isCorner ? SpotTokens.skinsFrameCornerGrip : side.dy != 0 ? SpotTokens.skinsFrameEdgeGrip : long(rect.height)
        return Color.clear.frame(width: width, height: height).contentShape(Rectangle())
            .overlay {
                if isCorner { Circle().fill(SpotTheme.skinInk).frame(width: SpotTokens.skinsFrameDot).shadow(color: SpotTheme.skinWordsShadow, radius: SpotTokens.skinsFrameShadow) }
            }
            .pointerStyle(.frameResize(position: place))
            .gesture(DragGesture(minimumDistance: 0, coordinateSpace: .named(Self.space)).onChanged { drag in
                let start = hold(rect)
                edit { $0.resize(from: start, side: side, to: drag.location) }
            }.onEnded { _ in letGo() })
            .offset(x: rect.midX + side.dx * rect.width / 2 - width / 2, y: rect.midY + side.dy * rect.height / 2 - height / 2)
    }

    private func hold(_ rect: CGRect) -> CGRect {
        if let start { return start }
        start = rect
        isHeld = true
        return rect
    }

    private func letGo() {
        start = nil
        isHeld = false
    }

    private func edit(_ work: (inout SkinFrame) -> Void) {
        guard var next = frame, let kept = shelf.skin else { return }
        work(&next)
        var skin = next.skin
        skin.lay = kept.lay
        if isOpen {
            var both = kept
            both.takeOpenPart(of: skin)
            shelf.change(both)
        } else {
            shelf.change(skin)
        }
    }

    private func listen(_ isOn: Bool) {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = isOn ? NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { event in
            scroll(by: event.scrollingDeltaY, isPrecise: event.hasPreciseScrollingDeltas)
            return nil
        } : nil
    }

    private func scroll(by delta: CGFloat, isPrecise: Bool) {
        let pace = isPrecise ? SpotTokens.skinsScrollZoom : SpotTokens.skinsWheelZoom
        edit { $0.zoom(to: $0.rect.width * exp(-delta * pace), about: pointer) }
    }
}
