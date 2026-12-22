import OpenspotCore
import SwiftUI

struct SkinsPictureForm: View {
    let shelf: ThemeShelf
    let picture: SpotSkinPicture?
    let columns: Int
    let card: CGSize?
    var shape: CGSize = Skin.square
    let isPanel: Bool
    let isOpen: Bool
    @Binding var isTouching: Bool
    let choose: () -> Void
    let removed: () -> Void

    var body: some View {
        if let skin = shelf.skin {
            VStack(alignment: .leading, spacing: SpotTokens.pageLookBlockGap) {
                VStack(spacing: SpotTokens.pageLookWords) {
                    SkinsPhoto(shelf: shelf, picture: picture, columns: columns, card: card, isOpen: isOpen, shape: shape)
                    toolbar
                }
                .frame(maxWidth: .infinity)
                if isPanel {
                    LookBlock(title: "Placement") {
                        LookPlacement(chosen: skin.lay) { lay in change { $0.lay = lay; $0[.zoom] = 1 } }
                    }
                }
                LookBlock(title: "Adjustments") {
                    row(.colour, symbol: "circle.lefthalf.filled")
                    row(.dim, title: picture?.facts.isLight == true ? "Brighten" : "Dim", symbol: picture?.facts.isLight == true ? "sun.max" : "moon")
                    row(.zoom, symbol: "plus.magnifyingglass")
                }
            }
        }
    }

    private var toolbar: some View {
        HStack(spacing: SpotTokens.pageRowGap) {
            Button { choose() } label: { Label("Replace", systemImage: "photo") }
                .help("Choose another picture")
            Divider().frame(height: SpotTokens.skinsRow)
            Button(role: .destructive) {
                removed()
                shelf.takeOffPicture()
            } label: {
                Label("Remove", systemImage: "trash")
                    .foregroundStyle(SpotTheme.settingsRemove)
            }
            .help("Remove the picture from this look")
        }
        .buttonStyle(.borderless)
        .font(SpotType.pageLine)
        .padding(.horizontal, SpotTokens.lookToolPadding + SpotTokens.pageLookWords)
        .padding(.vertical, SpotTokens.pageLookWords)
        .background(SpotTheme.settingsToolCard, in: Capsule())
        .overlay(Capsule().strokeBorder(Color.primary.opacity(SpotTheme.settingsRim), lineWidth: SpotTokens.pageRim))
        .shadow(color: SpotTheme.settingsTileFarShadow, radius: SpotTokens.lookToolbarShadow, y: SpotTokens.lookToolbarLift)
        .disabled(shelf.isReading)
    }

    private func row(_ number: Skin.Number, title: String? = nil, symbol: String? = nil, shows: Bool = false) -> some View {
        SkinsSlider(title: title ?? number.lookTitle, symbol: symbol, value: shelf.skin?[number] ?? number.standard, range: number.range, change: { value in change { $0[number] = value } }) { isEditing in
            if shows { isTouching = isEditing }
        }
    }

    private func change(_ work: (inout Skin) -> Void) {
        guard var skin = shelf.skin else { return }
        work(&skin)
        shelf.change(skin)
    }
}
