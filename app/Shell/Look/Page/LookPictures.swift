import OpenspotCore
import SwiftUI

struct LookPictures: View {
    let model: SpotsModel
    let shelf: ThemeShelf
    let spot: String?
    @State private var stock: [URL] = []
    @State private var isImporting = false
    @State private var isTouching = false
    @State private var kept: SpotSkinPicture?
    @State private var shape = Skin.square
    private let picking = LookPicking.shared

    var body: some View {
        VStack(alignment: .leading, spacing: SpotTokens.pageLookBlockGap) {
            if worn?.picture != nil, !picking.isChoosing {
                SkinsPictureForm(shelf: shelf, picture: loaded, columns: model.panel.columns, card: nil, shape: shape, isPanel: spot == nil, isOpen: false, isTouching: $isTouching, choose: { Task { await self.choose() } }) {}
            } else {
                group("Your pictures", yours, adds: true)
                group("Backgrounds", stock, adds: false)
            }
        }
        .modifier(LookFileDrop(isOn: !shelf.isReading) { await preview($0) })
        .task {
            shape = Self.shape(of: SpotSize.commonest(in: model.placements))
            await readStock()
        }
        .onDisappear { if picking.isChoosing { picking.cancel() } }
        .task(id: worn?.plainAtlas) { if let atlas = worn?.plainAtlas { kept = await SpotSkinPictures.shared.picture(atlas) } }
        .fileImporter(isPresented: $isImporting, allowedContentTypes: [.image]) { result in
            guard case .success(let url) = result else { return }
            Task {
                let isOpen = url.startAccessingSecurityScopedResource()
                defer { if isOpen { url.stopAccessingSecurityScopedResource() } }
                await preview(url)
            }
        }
    }

    private var loaded: SpotSkinPicture? {
        guard let atlas = worn?.plainAtlas else { return nil }
        return kept?.key == atlas ? kept : SpotSkinPictures.shared.cached(atlas) ?? kept
    }

    var worn: Skin? {
        spot == nil ? shelf.panel : shelf.target.spot == LookTarget(spot).spot && (!shelf.follows || shelf.target.id != shelf.target.spot) ? shelf.skin : nil
    }

    private func choose() async {
        let studio = model.lookStudio
        picking.start(from: worn?.picture, cancel: cancel) { Task { await studio.endTry(keeps: true) } }
        if let spot = spot.flatMap({ LookTarget($0).spot }) {
            await studio.startTry(of: spot)
        } else {
            await shelf.hold()
        }
    }

    private func cancel() {
        picking.end()
        let studio = model.lookStudio
        Task { await studio.endTry(keeps: false) }
    }

    private func isWorn(_ picture: URL) -> Bool {
        guard let worn = worn?.picture else { return false }
        return worn == picture || worn.deletingPathExtension().lastPathComponent == picture.deletingPathExtension().lastPathComponent
    }

    private func preview(_ picture: URL) async {
        if !picking.isChoosing { await choose() }
        await wear(picture)
    }

    private func wear(_ picture: URL) async {
        if let spot {
            if !model.lookStudio.isTrying { await model.lookStudio.aim(at: LookTarget(spot)) }
            _ = await shelf.wear(picture: picture)
        } else {
            await model.lookStudio.wear(picture: picture)
        }
        await shelf.refresh()
        picking.take(worn?.picture)
        if let worn { await LookMaterialCard.warm(worn) }
    }

    private func trash(_ picture: URL) async {
        await shelf.trash(photo: picture)
        if picking.isChoosing { picking.take(worn?.picture) }
    }

    private static func shape(of size: SpotSize?) -> CGSize {
        guard let size else { return Skin.square }
        return CGSize(width: SpotTokens.width(columns: size.columns), height: SpotTokens.height(rows: size.rows))
    }

    private func readStock() async {
        stock = await Task.detached(priority: .utility) { StockPictures.read() }.value
    }

    private var yours: [URL] {
        shelf.list.photos
    }

    private func group(_ title: String, _ pictures: [URL], adds: Bool) -> some View {
        LookBlock(title: title) {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: SpotTokens.pageLookPhoto), spacing: SpotTokens.pageLookWords)], alignment: .leading, spacing: SpotTokens.pageLookWords) {
                if adds {
                    LookAddTile(title: "Choose a Picture") { isImporting = true }
                        .frame(minHeight: SpotTokens.pageLookPhoto)
                }
                ForEach(pictures, id: \.self) { picture in
                    if adds {
                        tile(picture)
                            .contextMenu {
                                Button("Move to Trash", systemImage: "trash", role: .destructive) { Task { await trash(picture) } }
                            }
                    } else {
                        tile(picture)
                    }
                }
            }
        }
    }

    private func tile(_ picture: URL) -> some View {
        let shape = SpotRoundShape(radius: SpotTokens.pageLookChipPadding)
        let isChosen = picking.isChoosing && isWorn(picture)
        return Button {
            guard !shelf.isReading else { return }
            Task { await preview(picture) }
        } label: {
            AsyncImage(url: picture) { image in
                image.resizable().scaledToFill()
            } placeholder: {
                Color.primary.opacity(SpotTheme.settingsQuietFill)
            }
            .frame(minWidth: SpotTokens.pageLookPhoto, maxWidth: .infinity, minHeight: SpotTokens.pageLookPhoto, maxHeight: SpotTokens.pageLookPhoto)
            .clipShape(shape)
            .overlay { if isChosen { shape.strokeBorder(Color.accentColor, lineWidth: SpotTokens.pageLookRing) } }
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .help(picture.deletingPathExtension().lastPathComponent)
        .accessibilityLabel(picture.deletingPathExtension().lastPathComponent)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }
}
