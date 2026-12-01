import Foundation

extension ReadSources {
    func page(of url: String, in browsers: [Browser], asks: Bool) async throws -> TextBlock? {
        let want = Self.bare(url)
        guard !want.isEmpty else { return nil }
        for browser in browsers where mac.place(of: browser.bundleID) != nil {
            guard (try? await allows(browser.bundleID, named: name(of: browser), asks: asks)) == true, let values = await mac.run(browser.tabsScript) else { continue }
            for start in stride(from: 0, to: values.count - values.count % 5, by: 5) where Self.bare(values[start]) == want {
                let title = values[start + 1].replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;")
                let html = await mac.run(browser.source(window: values[start + 2], tab: values[start + 3]))?.first.flatMap { $0.isEmpty ? nil : $0 } ?? "<title>\(title)</title>"
                let block = PageRead(html: html, url: values[start]).block
                return TextBlock(fields: block.fields + [TextBlock.Field(key: "app", value: browser.bundleID)])
            }
        }
        return nil
    }

    static func bare(_ link: String) -> String {
        link.replacing(#/(?i)^[a-z]+:\/\//#, with: "").replacing(#/(?i)^www\./#, with: "").replacing(#/[?#].*$/#, with: "")
            .replacing(#/\/+$/#, with: "").lowercased()
    }
}
