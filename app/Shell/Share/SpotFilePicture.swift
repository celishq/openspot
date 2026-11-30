import OpenspotCore
import SwiftUI

struct SpotFilePicture: View {
    let glyph: String
    var side = SpotTokens.sharedPictureSide

    var body: some View {
        ZStack {
            Image(systemName: "doc.fill").font(SpotType.sharedDocument).foregroundStyle(SpotTheme.sharedPaper)
            Image(systemName: glyph).font(SpotType.sharedGlyph).foregroundStyle(SpotTheme.sharedGlyph).offset(y: SpotTokens.sharedGlyphDrop)
        }
        .fixedSize()
        .scaleEffect(side / SpotTokens.sharedPictureSide)
        .frame(width: side * SpotTokens.sharedPictureWidth / SpotTokens.sharedPictureSide, height: side)
    }
}
