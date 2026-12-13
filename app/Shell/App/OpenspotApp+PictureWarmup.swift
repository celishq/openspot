import AppKit
import OpenspotCore

extension OpenspotApp: PictureWarmup {
    func prepare(_ items: [SpotItem], glyphs: [String]) async {
        if !glyphs.isEmpty { SpotItemIcon.bind(glyphs: glyphs) }
        await SpotIconStore.shared.prepare(items)
    }

    func prepareCards(glyphs: [String]) {
        SpotItemIcon.prepare(glyphs: glyphs, size: SpotTokens.glyph)
    }
}
