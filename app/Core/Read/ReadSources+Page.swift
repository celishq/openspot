import Foundation

extension ReadSources {
    func page(of url: String, in browsers: [Browser], asks: Bool) async throws -> TextBlock? {
        let want = Self.bare(url)
        guard !want.isEmpty else { return nil }
        for browser in browsers where mac.place(of: browser.bundleID) != nil {
            let tabs = (try? await tabs(of: browser.bundleID, in: browsers, asks: asks)) ?? []
            guard let tab = tabs.first(where: { Self.bare($0.value("url") ?? "") == want }), let window = tab.value("window"), let index = tab.value("index") else { continue }
            let title = (tab.value("title") ?? "").replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;")
            let html = await mac.run(browser.source(window: window, tab: index))?.first.flatMap { $0.isEmpty ? nil : $0 } ?? "<title>\(title)</title>"
            let block = PageRead(html: html, url: tab.value("url") ?? url).block
            return TextBlock(fields: block.fields + [TextBlock.Field(key: "app", value: browser.bundleID)])
        }
        return nil
    }

    static func bare(_ link: String) -> String {
        link.replacing(#/(?i)^[a-z]+:\/\//#, with: "").replacing(#/(?i)^www\./#, with: "").replacing(#/[?#].*$/#, with: "")
            .replacing(#/\/+$/#, with: "").lowercased()
    }
}
