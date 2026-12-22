import OpenspotCore
import SwiftUI

struct SkinsLibrary<Placed: View>: View {
    let isBusy: Bool
    var used: [URL] = []
    let addFile: () -> Void
    let add: (URL) -> Void
    let trash: (URL) -> Void
    let placed: Placed
    @State private var stock: [URL] = []

    var body: some View {
        VStack(alignment: .leading, spacing: SpotTokens.pageLookBlockGap) {
            LookBlock(title: "Your Stickers") { grid(used, adds: true) }
            placed
            if !stock.isEmpty {
                LookBlock(title: "Stickers") { grid(stock) }
            }
        }
        .task { stock = await Task.detached { StockStickers.read(in: StockStickers.folder) }.value }
    }

    private var cell: SpotRoundShape { SpotRoundShape(SurfaceEdge(radius: SpotTokens.skinsFrameCorner)) }

    private func grid(_ pictures: [URL], adds: Bool = false) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: SpotTokens.skinsStockCell, maximum: SpotTokens.skinsStockCell), spacing: SpotTokens.skinsChoiceInset * 2, alignment: .leading)], alignment: .leading, spacing: SpotTokens.skinsChoiceInset * 2) {
            if adds {
                LookAddTile(title: "Choose a Sticker") { addFile() }
                    .frame(width: SpotTokens.skinsStockCell, height: SpotTokens.skinsStockCell)
                    .disabled(isBusy)
            }
            ForEach(pictures, id: \.self) { picture in
                Button { add(picture) } label: {
                    SpotSkinStickerView(picture: picture)
                        .padding(SpotTokens.skinsChoiceInset)
                        .frame(width: SpotTokens.skinsStockCell, height: SpotTokens.skinsStockCell)
                        .background(SpotTheme.ink.opacity(SpotTheme.skinChoice), in: cell)
                        .clipShape(cell)
                }
                .buttonStyle(.plain)
                .disabled(isBusy)
                .help(picture.deletingPathExtension().lastPathComponent)
                .accessibilityLabel(picture.deletingPathExtension().lastPathComponent)
                .contextMenu {
                    if adds {
                        Button("Move to Trash", systemImage: "trash", role: .destructive) { trash(picture) }
                    }
                }
            }
        }
    }
}
