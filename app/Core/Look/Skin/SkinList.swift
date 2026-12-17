import Foundation

public struct SkinList: Equatable, Sendable {
    public var saved: [URL] = []
    public var drafts: [URL] = []
    public var cardLooks: [URL] = []
    public var stickers: [URL] = []
    public var pictures: [URL: URL] = [:]
    public var photos: [URL] = []
    public var themed: [String: Skin] = [:]

    public init() {}

    static func read(skins: URL, looks: URL, with worn: Skin?, limit: Int) -> SkinList {
        let panels = read(skins, kind: Skin.kind, with: worn.flatMap { $0.isLook ? nil : $0 })
        let found = read(looks, kind: Skin.lookKind, with: nil)
        var list = SkinList()
        list.stickers = stickers(of: (panels + found).sorted { $0.made > $1.made }, limit: limit)
        list.saved = panels.filter(\.skin.saved).sorted { byName($0.url, $1.url) }.map(\.url)
        list.drafts = panels.filter { !$0.skin.saved }.sorted { $0.made > $1.made }.prefix(limit).map(\.url)
        if let worn, !worn.isLook, !worn.saved, !list.drafts.contains(where: { $0.standardizedFileURL == worn.folder.standardizedFileURL }) {
            list.drafts.insert(worn.folder, at: 0)
        }
        list.cardLooks = found.sorted { byName($0.url, $1.url) }.map(\.url)
        list.photos = photos(of: panels + found, limit: limit)
        for item in panels.sorted(by: { byName($0.url, $1.url) }) {
            if let theme = item.skin.theme, list.themed[theme] == nil { list.themed[theme] = item.skin }
        }
        for item in panels + found {
            if let picture = item.skin.picture ?? item.skin.stickers.first?.picture { list.pictures[item.url] = picture }
        }
        return list
    }

    private static func read(_ folder: URL, kind: String, with worn: Skin?) -> [(url: URL, skin: Skin, made: Date)] {
        let files = FileManager.default
        let names = (try? files.contentsOfDirectory(atPath: folder.path)) ?? []
        var found = names.filter { $0.hasSuffix(".\(kind)") }.map { folder.appendingPathComponent($0, isDirectory: true) }
        if let worn, !found.contains(where: { $0.standardizedFileURL == worn.folder.standardizedFileURL }) { found.append(worn.folder) }
        return found.compactMap { place in
            guard let skin = try? Skin(folder: place) else { return nil }
            let made = (try? files.attributesOfItem(atPath: place.path)[.creationDate] as? Date) ?? .distantPast
            return (place, skin, made)
        }
    }

    private static func byName(_ one: URL, _ two: URL) -> Bool {
        Skin.name(of: one).localizedStandardCompare(Skin.name(of: two)) == .orderedAscending
    }

    private static func stickers(of items: [(url: URL, skin: Skin, made: Date)], limit: Int) -> [URL] {
        var seen = Set<String>(), found: [URL] = []
        let used = items.flatMap(\.skin.stickers).map(\.picture)
        let kept = items.flatMap { item in SkinStickerFiles.read(in: item.url).sorted().map { item.url.appendingPathComponent($0) } }
        for picture in used + kept where found.count < limit && FileManager.default.fileExists(atPath: picture.path) {
            guard seen.insert(root(of: picture)).inserted else { continue }
            found.append(picture)
        }
        return found
    }

    private static let photoKinds: Set<String> = ["png", "jpg", "jpeg", "heic", "webp", "gif", "tiff", "avif"]

    private static func photos(of items: [(url: URL, skin: Skin, made: Date)], limit: Int) -> [URL] {
        let files = FileManager.default
        let stickers = Set(items.flatMap { $0.skin.stickers.map { root(of: $0.picture) } })
        let worn = Set(items.compactMap { $0.skin.picture?.lastPathComponent })
        var found: [(url: URL, made: Date)] = []
        for item in items {
            let names = (try? files.contentsOfDirectory(atPath: item.url.path)) ?? []
            let marked = SkinStickerFiles.read(in: item.url)
            for name in names where photoKinds.contains((name as NSString).pathExtension.lowercased()) && (worn.contains(name) || !marked.contains(name) && !stickers.contains(root(of: item.url.appendingPathComponent(name)))) {
                let url = item.url.appendingPathComponent(name)
                let made = (try? files.attributesOfItem(atPath: url.path)[.modificationDate] as? Date) ?? .distantPast
                found.append((url, made))
            }
        }
        var seen = Set<String>()
        return found.sorted { $0.made > $1.made }.filter { seen.insert(stem(of: $0.url)).inserted }.prefix(limit).map(\.url)
    }

    static func root(of picture: URL) -> String {
        var words = picture.deletingPathExtension().lastPathComponent.lowercased().split(separator: " ")
        while words.count > 1, let last = words.last, Int(last) != nil { words.removeLast() }
        return words.joined(separator: " ")
    }

    private static func stem(of picture: URL) -> String {
        let title = picture.deletingPathExtension().lastPathComponent.lowercased()
        guard let space = title.lastIndex(of: " "), Int(title[title.index(after: space)...]) != nil else { return title }
        return String(title[..<space])
    }
}
