import Foundation

struct LinkCache: Sendable {
    static let byteLimit = 64 << 20

    let folder: CappedFolder

    static func standard(_ places: AppPlaces) -> LinkCache {
        let url = AppCache.folder(environment: places.environment, home: places.home).appendingPathComponent("links", isDirectory: true)
        return LinkCache(folder: CappedFolder(url: url, limit: byteLimit))
    }

    func icon(of url: URL) -> String? {
        Logo(of: url)?.text ?? siteIcon(of: url).kept()?.path
    }

    func answer(for url: URL) -> TextBlock? {
        guard let text = try? String(contentsOf: pageFile(of: url), encoding: .utf8),
              let page = TextBlock.blocks(in: text).first.flatMap(LinkPage.init(block:)) else { return nil }
        return block(of: page, for: url)
    }

    func hint(for url: URL) -> TextBlock {
        LinkPage(url: url.absoluteString).block(icon: icon(of: url))
    }

    func keep(_ page: LinkPage, of url: URL) throws -> TextBlock {
        if let bytes = page.icon, !bytes.isEmpty { try folder.write(bytes, to: siteIcon(of: url).file) }
        try folder.write(Data(page.block(icon: nil).text.utf8), to: pageFile(of: url))
        return block(of: page, for: url)
    }

    private func block(of page: LinkPage, for url: URL) -> TextBlock {
        LinkPage(url: url.absoluteString, title: page.title).block(icon: icon(of: url))
    }

    private func siteIcon(of url: URL) -> SiteIcon {
        SiteIcon(of: url, in: folder)
    }

    private func pageFile(of url: URL) -> URL {
        folder.file(of: url.absoluteString, kind: "page")
    }
}
