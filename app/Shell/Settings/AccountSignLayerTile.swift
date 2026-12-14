import OpenspotCore
import SwiftUI

struct AccountSignLayerTile: View {
    let book: SettingsBook
    let key: String
    let chop: Chop
    let layer: ChopLayer
    @State private var pictures: ChopPictures?
    @State private var isTargeted = false

    var body: some View {
        let shape = SpotRoundShape(radius: SpotTokens.accountLayerCorner)
        let room = SpotTokens.accountLayerTile - SpotTokens.accountLayerInset * 2
        picture(room: room)
            .frame(width: room, height: room)
            .frame(width: SpotTokens.accountLayerTile, height: SpotTokens.accountLayerTile)
            .background(Color.primary.opacity(SpotTheme.settingsQuietFill), in: shape)
            .overlay { shape.strokeBorder(isTargeted ? Color.accentColor : .clear, lineWidth: SpotTokens.accountCardRing) }
            .contentShape(Rectangle())
            .dropDestination(for: URL.self) { files, _ in
                guard let file = files.first else { return false }
                Task { await book.place(file, asSign: layer) }
                return true
            } isTargeted: { isTargeted = $0 }
            .task(id: chop) { pictures = await chop.readPictures() }
            .help("Drop a file here")
            .accessibilityLabel("\(layer.title) preview")
    }

    @ViewBuilder
    private func picture(room: CGFloat) -> some View {
        switch layer {
        case .shape:
            if let shape = pictures?.shape {
                Rectangle().fill(.secondary).mask(Image(nsImage: shape).resizable())
            } else {
                ChopScallop().fill(.secondary)
            }
        case .body:
            if let body = pictures?.body {
                Image(nsImage: body).resizable().scaledToFill().frame(width: room, height: room).clipShape(SpotRoundShape(radius: SpotTokens.accountLayerInset))
            } else {
                foil(room: room, isColored: true)
            }
        case .relief:
            if let art = pictures?.art {
                if chop.artIsShape {
                    Rectangle().fill(.primary).mask(Image(nsImage: art).resizable())
                } else {
                    Image(nsImage: art).resizable().scaledToFill().frame(width: room, height: room).clipShape(SpotRoundShape(radius: SpotTokens.accountLayerInset))
                }
            }
        case .finish:
            if chop.hasFoil {
                if let mask = pictures?.mask {
                    foil(room: room, isColored: chop.hasFoilColor).mask(Image(nsImage: mask).resizable().luminanceToAlpha())
                } else {
                    foil(room: room, isColored: chop.hasFoilColor)
                }
            }
        }
    }

    private func foil(room: CGFloat, isColored: Bool) -> some View {
        Rectangle().fill(SpotTheme.foilBase)
            .colorEffect(KeyLook(key: key).shader(size: CGSize(width: room, height: room), tilt: .zero))
            .saturation(isColored ? SpotTheme.chopFoilColor : SpotTheme.chopSheenColor)
            .clipShape(SpotRoundShape(radius: SpotTokens.accountLayerInset))
    }
}
