import Foundation

extension ReadSources {
    func tab(showing url: String, html: Bool, in browsers: [Browser], asks: Bool) async throws -> String {
        let want = Self.bare(url)
        guard !want.isEmpty else { return "" }
        for browser in browsers where apps.place(of: browser.bundleID) != nil {
            let tabs = (try? await tabs(of: browser.bundleID, in: browsers, asks: asks)) ?? []
            let shown = tabs.first { Self.bare($0.value("url") ?? "") == want }
            guard let shown, let window = shown.value("window"), let index = shown.value("index") else { continue }
            guard html else {
                let fields = [("url", shown.value("url")), ("title", shown.value("title")), ("app", browser.bundleID)]
                return TextBlock(fields: fields.compactMap { key, value in value.map { TextBlock.Field(key: key, value: $0) } }).text + "\n"
            }
            let source = await mac.run(browser.source(window: window, tab: index))?.first ?? ""
            return source.isEmpty ? "" : source + "\n"
        }
        return ""
    }

    static func bare(_ link: String) -> String {
        link.replacing(#/(?i)^[a-z]+:\/\//#, with: "").replacing(#/(?i)^www\./#, with: "").replacing(#/[?#].*$/#, with: "")
            .replacing(#/\/+$/#, with: "").lowercased()
    }
}
