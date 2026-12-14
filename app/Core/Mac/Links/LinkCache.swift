import Foundation

struct LinkCache: Sendable {
    static let byteLimit = 64 << 20

    let folder: CappedFolder

    static func standard(_ places: AppPlaces) -> LinkCache {
        let url = AppCache.folder(environment: places.environment, home: places.home).appendingPathComponent("links", isDirectory: true)
        return LinkCache(folder: CappedFolder(url: url, limit: byteLimit))
    }

    func icon(of url: URL) -> SiteIcon {
        SiteIcon(of: url, in: folder)
    }

    func answer(for url: URL) -> TextBlock? {
        guard let text = try? String(contentsOf: pageFile(of: url), encoding: .utf8),
              let page = TextBlock.blocks(in: text).first.flatMap(LinkPage.init(block:)) else { return nil }
        return page.block(icon: icon(of: url).kept())
    }

    func hint(for url: URL) -> TextBlock {
        LinkPage(url: url.absoluteString).block(icon: icon(of: url).kept())
    }

    func keep(_ page: LinkPage, of url: URL) throws -> TextBlock {
        let icon = icon(of: url)
        if let bytes = page.icon, !bytes.isEmpty { try folder.write(bytes, to: icon.file) }
        try folder.write(Data(page.block(icon: nil).text.utf8), to: pageFile(of: url))
        return page.block(icon: icon.kept())
    }

    private func pageFile(of url: URL) -> URL {
        folder.file(of: url.absoluteString, kind: "page")
    }
}
