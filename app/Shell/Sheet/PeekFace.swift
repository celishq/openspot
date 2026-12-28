import OpenspotCore
import SwiftUI

struct PeekFace: View {
    let model: SpotsModel
    let peek: Peek
    var pane: PeekPane?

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
            PeekVideo(model: model, path: path, isInFloat: pane == nil)
                .clipShape(inner)
        case .color(let hex):
            inner.fill(PartColor(text: hex)?.colour ?? SpotTheme.ink)
        case .text(let text):
            PeekColumn(pane: pane, isMeasured: false) {
                Text(text)
                    .font(SpotType.body)
                    .foregroundStyle(SpotTheme.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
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
            PeekColumn(pane: pane, isMeasured: true) {
                NodeTree(tree: tree, pictureTimes: [:])
                    .environment(\.spotNode, NodeContext(variants: Peek.variants))
            }
        }
    }
}

private struct PeekVideo: View {
    let model: SpotsModel
    let path: String
    let isInFloat: Bool

    var body: some View {
        SheetPicture(arrived: SpotPictureStore.Key(path: path, changed: nil))
            .environment(\.spotViewPlace, SpotViewPlace(model: model, place: .preview))
            .environment(\.spotMoves, isInFloat || model.peekPlays)
    }
}

private struct PeekColumn<Content: View>: View {
    let pane: PeekPane?
    let isMeasured: Bool
    @ViewBuilder let content: Content

    var body: some View {
        GeometryReader { proxy in
            if let pane {
                column(proxy.size.height)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height - proxy.size.height } action: { if isMeasured { pane.measure(beyond: $0) } }
                    .modifier(PeekScroll(pane: pane))
            } else {
                ScrollView { column(proxy.size.height) }
                    .scrollBounceBehavior(.basedOnSize)
            }
        }
        .clipped()
    }

    private func column(_ height: CGFloat) -> some View {
        content
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .padding(SpotTokens.padding)
            .modifier(PeekRoom(height: height))
    }
}

private struct PeekScroll: ViewModifier {
    let pane: PeekPane

    func body(content: Content) -> some View {
        content.offset(y: -pane.scroll)
    }
}
