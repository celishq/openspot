import OpenspotCore
import SwiftUI

struct LookStickers: View {
    let model: SpotsModel
    let shelf: ThemeShelf
    let spot: String?
    @State private var isImporting = false

    var body: some View {
        VStack(alignment: .leading, spacing: SpotTokens.pageLookBlockGap) {
            library
        }
    }

    private var library: some View {
        SkinsLibrary(isBusy: shelf.isReading, used: shelf.list.stickers, addFile: { isImporting = true }, add: { url in
            Task { await add(url) }
        }, trash: { url in
            Task { await shelf.trash(sticker: url) }
        }, placed: LookStickerLayers(model: model, shelf: shelf, spot: spot))
        .modifier(LookFileDrop(isOn: !shelf.isReading) { await add($0) })
        .fileImporter(isPresented: $isImporting, allowedContentTypes: [.image]) { result in
            guard case .success(let url) = result else { return }
            Task {
                let isOpen = url.startAccessingSecurityScopedResource()
                defer { if isOpen { url.stopAccessingSecurityScopedResource() } }
                await add(url)
            }
        }
    }

    private func add(_ url: URL) async {
        await model.lookStudio.add(sticker: url, to: LookTarget(spot))
    }
}
