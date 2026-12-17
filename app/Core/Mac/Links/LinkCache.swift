import Foundation

struct LinkCache: Sendable {
    static let byteLimit = 64 << 20

    let folder: CappedFolder

    static func standard(_ places: AppPlaces) -> LinkCache {
        let url = AppCache.folder(environment: places.environment, home: places.home).appendingPathComponent("links", isDirectory: true)
        return LinkCache(folder: CappedFolder(url: url, limit: byteLimit))
    }

    func icon(of url: URL) -> String? {
        if let logo = Logo(of: url) { return logo.text }
        let file = iconFile(of: url)
        return folder.has(file) ? file.path : nil
    }

    func page(of url: URL) -> LinkPage? {
        guard let text = try? String(contentsOf: pageFile(of: url), encoding: .utf8) else { return nil }
        return TextBlock.blocks(in: text).first.map(LinkPage.init(block:))
    }

    func keep(_ page: LinkPage, of url: URL) throws {
        if let bytes = page.icon, !bytes.isEmpty { try folder.write(bytes, to: iconFile(of: url)) }
        try folder.write(Data(page.block(of: url, icon: nil).text.utf8), to: pageFile(of: url))
    }

    private func iconFile(of url: URL) -> URL {
        folder.file(named: "\(url.host()?.lowercased() ?? "").icon.png")
    }

    private func pageFile(of url: URL) -> URL {
        folder.file(of: url.absoluteString, kind: "page")
    }
}
