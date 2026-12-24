import Foundation

extension SpotItem {
    var searchText: SearchText {
        SearchText(title: title, subtitle: subtitle, keywords: keywords, glyph: glyph, link: fields.first { $0.key == "url" }?.value)
    }
}
