import OpenspotCore
import SwiftUI

struct LookStickers: View {
    let model: SpotsModel
    let shelf: SkinShelf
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
            Task { await shelf.trash(photo: url) }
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
        guard let spot else {
            let shelf = await model.lookStudio.ensurePanel()
            let isAdded = await shelf.addSticker(url, part: .panel, x: SkinSticker.middle, y: SkinSticker.middle)
            await shelf.refresh()
            if isAdded { open(shelf, onCard: false) }
            return
        }
        await model.lookStudio.aim(at: LookTarget(spot))
        let isAdded = await shelf.addSticker(url, part: .cards, x: SkinSticker.middle, y: SkinSticker.middle, on: model.visible.first { $0.id == spot }?.size)
        await shelf.refresh()
        if isAdded { open(shelf, onCard: true) }
    }

    private func open(_ shelf: SkinShelf, onCard: Bool) {
        guard let added = shelf.skin?.stickers.last else { return }
        model.pickSticker(added.id, onCard: onCard)
    }
}
