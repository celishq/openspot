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
        guard let spot else {
            let shelf = await model.lookStudio.ensurePanel()
            let isAdded = await shelf.addSticker(url, part: .panel, x: SkinSticker.middle, y: SkinSticker.middle)
            await shelf.refresh()
            if isAdded { open(shelf, onCard: false) }
            return
        }
        await model.lookStudio.aim(at: LookTarget(spot))
        if shelf.follows, LookTarget(spot).spot != spot { await shelf.newLook() }
        let isAdded = await shelf.addSticker(url, part: .cards, x: SkinSticker.middle, y: SkinSticker.middle, on: frame(of: spot))
        await shelf.refresh()
        if isAdded { open(shelf, onCard: true) }
    }

    private func frame(of spot: String) -> LookFrame? {
        let id = LookTarget(spot).spot ?? spot
        if model.lookCard == id {
            guard model.lookStudio.isAlone, let frame = model.lookFrame, frame != .menu else { return nil }
            return frame
        }
        return model.visible.first { $0.id == id }.map { .card($0.size) }
    }

    private func open(_ shelf: SkinShelf, onCard: Bool) {
        guard let added = shelf.skin?.stickers.last else { return }
        model.pickSticker(added.id, onCard: onCard)
    }
}
