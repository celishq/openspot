import OpenspotCore
import SwiftUI

struct SpotPeekView: View {
    let model: SpotsModel
    let row: CGRect?

    var body: some View {
        if let rect = model.peekPane.rect, let source = row ?? model.peekPane.source {
            let isOpen = model.peekPane.isOpen
            let shape = SpotSurfaceShape(rect: isOpen ? rect : source, radius: SpotTokens.cardRadius)
            let morph = SheetMorph(card: source, sheet: rect)
            ZStack(alignment: .topLeading) {
                Color.clear
                    .spotGlass(in: shape)
                    .morph(isOpen ? 1 : 0, opacity: { 1 - SheetMorph.cardOpacity(at: $0) })
                if let peek = model.peekPane.peek {
                    PeekFace(model: model, peek: peek)
                        .frame(width: rect.width, height: rect.height)
                        .offset(x: rect.minX, y: rect.minY)
                        .morph(isOpen ? 1 : 0, offset: { [morph] in
                            let corner = morph.origin(at: $0)
                            return CGSize(width: corner.x - morph.sheet.minX, height: corner.y - morph.sheet.minY)
                        }, opacity: { SheetMorph.contentOpacity(at: $0, isOpen: isOpen) })
                        .clipShape(shape)
                }
            }
            .allowsHitTesting(false)
        }
    }
}

private struct PeekVideo: View {
    let model: SpotsModel
    let path: String

    var body: some View {
        SheetPicture(arrived: SpotPictureStore.Key(path: path, changed: nil))
            .environment(\.spotViewPlace, SpotViewPlace(model: model, place: .preview))
            .environment(\.spotMoves, model.peekPlays)
    }
}

private struct PeekText: View {
    let model: SpotsModel
    let text: String

    var body: some View {
        Color.clear
            .overlay(alignment: .topLeading) {
                Text(text)
                    .font(SpotType.body)
                    .foregroundStyle(SpotTheme.ink)
                    .padding(SpotTokens.padding)
                    .fixedSize(horizontal: false, vertical: true)
                    .offset(y: -model.peekPane.scroll)
            }
            .clipped()
    }
}

private struct PeekBlocks: View {
    let model: SpotsModel
    let tree: ViewTree

    var body: some View {
        GeometryReader { proxy in
            NodeTree(tree: tree, pictureTimes: [:])
                .environment(\.spotNode, NodeContext(variants: Peek.variants))
                .padding(SpotTokens.padding)
                .modifier(PeekRoom(height: proxy.size.height))
                .onGeometryChange(for: CGFloat.self) { $0.size.height - proxy.size.height } action: { model.peekPane.measure(beyond: $0) }
                .modifier(PeekScroll(pane: model.peekPane))
        }
        .clipped()
    }
}

private struct PeekScroll: ViewModifier {
    let pane: PeekPane

    func body(content: Content) -> some View {
        content.offset(y: -pane.scroll)
    }
}

private struct PeekFace: View {
    let model: SpotsModel
    let peek: Peek

    private var inner: SpotRoundShape {
        SpotRoundShape(SurfaceEdge.sheet.inner())
    }

    var body: some View {
        VStack(alignment: .leading, spacing: SpotTokens.padding) {
            look
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            if !peek.title.isEmpty {
                VStack(alignment: .leading, spacing: SpotType.lineGap) {
                    Text(peek.title)
                        .font(SpotType.body)
                        .foregroundStyle(SpotTheme.ink)
                        .lineLimit(peek.wordLines)
                    if let caption = peek.caption {
                        Text(caption)
                            .font(SpotType.detail)
                            .modifier(SpotSecondaryText())
                            .lineLimit(peek.wordLines)
                    }
                }
                .padding(.horizontal, SpotTokens.padding)
            }
        }
        .padding(SpotTokens.padding)
    }

    @ViewBuilder
    private var look: some View {
        switch peek.look {
        case .picture(let path):
            SheetPicture(arrived: SpotPictureStore.Key(path: path, changed: nil), fits: true)
                .clipShape(inner)
        case .file(let path):
            SpotPeekThumbnail(path: path)
        case .video(let path):
            PeekVideo(model: model, path: path)
                .clipShape(inner)
        case .color(let hex):
            inner.fill(PartColor(text: hex)?.colour ?? SpotTheme.ink)
        case .text(let text):
            PeekText(model: model, text: text)
        case .link(let url, let host):
            VStack(alignment: .leading, spacing: SpotType.lineGap) {
                Image(systemName: "link")
                    .font(SpotType.itemSymbol(side: SpotTokens.listIconSize))
                    .foregroundStyle(SpotTheme.glassInk)
                    .frame(width: SpotTokens.listIconSize, height: SpotTokens.listIconSize, alignment: .leading)
                if let host {
                    Text(host)
                        .font(SpotType.title)
                        .foregroundStyle(SpotTheme.ink)
                        .lineLimit(1)
                }
                Text(url)
                    .font(SpotType.detail)
                    .modifier(SpotSecondaryText())
                    .lineLimit(4)
            }
            .padding(SpotTokens.padding)
        case .blocks(let tree):
            PeekBlocks(model: model, tree: tree)
        }
    }
}
