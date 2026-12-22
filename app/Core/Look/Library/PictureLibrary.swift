import Foundation

public struct PictureLibrary: Sendable {
    public enum Kind: String, CaseIterable, Sendable {
        case pictures, stickers
    }

    public struct Shown: Equatable, Sendable {
        public var photos: [URL] = []
        public var stickers: [URL] = []

        public init() {}
    }

    private static let kinds: Set<String> = ["png", "jpg", "jpeg", "heic", "webp", "gif", "tiff", "avif"]
    public static let stock = [StockPictures.folder, StockStickers.folder].compactMap { $0 }

    let folder: URL
    let stock: [URL]

    public init(folder: URL, stock: [URL] = PictureLibrary.stock) {
        self.folder = folder
        self.stock = stock
    }

    public func read() -> Shown {
        var shown = Shown()
        shown.photos = files(of: .pictures)
        shown.stickers = files(of: .stickers)
        return shown
    }

    @discardableResult
    func add(_ picture: URL, as kind: Kind) throws -> URL {
        let home = picture.deletingLastPathComponent().standardizedFileURL
        guard !(stock + Kind.allCases.map(place)).contains(where: { $0.standardizedFileURL == home }) else { return picture }
        let kept = try twin(of: picture, as: kind) ?? Self.copy(picture, into: place(kind))
        try? FileManager.default.setAttributes([.modificationDate: Date()], ofItemAtPath: kept.path)
        return kept
    }

    func holds(_ picture: URL) -> Bool {
        (stock + Kind.allCases.map(place)).contains { Self.twin(of: picture, in: $0) != nil }
    }

    static func copy(_ picture: URL, into folder: URL, avoiding taken: Set<String> = []) throws -> URL {
        let files = FileManager.default
        try files.createDirectory(at: folder, withIntermediateDirectories: true)
        let kind = picture.pathExtension.isEmpty ? "png" : picture.pathExtension.lowercased()
        let title = picture.deletingPathExtension().lastPathComponent.trimmingCharacters(in: CharacterSet(charactersIn: "."))
        let base = title.isEmpty ? "Picture" : title
        let same = folder.appendingPathComponent("\(base).\(kind)")
        if !taken.contains(same.lastPathComponent), files.contentsEqual(atPath: same.path, andPath: picture.path) { return same }
        let place = FreeName(base).first(in: folder, kind: kind)
        try files.copyItem(at: picture, to: place)
        return place
    }

    func rename(sticker: URL, to title: String) {
        guard let kept = twin(of: sticker, as: .stickers) else { return }
        try? FileManager.default.moveItem(at: kept, to: Self.place(beside: kept, named: title))
    }

    static func title(from name: String) -> String {
        name.replacing("/", with: "-").replacing(":", with: "-").trimmingCharacters(in: CharacterSet(charactersIn: ".").union(.whitespacesAndNewlines))
    }

    static func copy(_ picture: URL, named title: String) throws -> URL {
        let place = place(beside: picture, named: title)
        if isSameName(place, picture) {
            try FileManager.default.moveItem(at: picture, to: place)
        } else {
            try FileManager.default.copyItem(at: picture, to: place)
        }
        return place
    }

    private static func place(beside picture: URL, named title: String) -> URL {
        let folder = picture.deletingLastPathComponent(), kind = picture.pathExtension
        let same = folder.appendingPathComponent("\(title).\(kind)")
        return isSameName(same, picture) ? same : FreeName(title).first(in: folder, kind: kind)
    }

    private static func isSameName(_ one: URL, _ other: URL) -> Bool {
        one.lastPathComponent.lowercased() == other.lastPathComponent.lowercased()
    }

    private func place(_ kind: Kind) -> URL {
        folder.appendingPathComponent(kind.rawValue, isDirectory: true)
    }

    private func twin(of picture: URL, as kind: Kind) -> URL? {
        Self.twin(of: picture, in: place(kind))
    }

    private static func twin(of picture: URL, in folder: URL) -> URL? {
        let files = FileManager.default
        let size = { (url: URL) in (try? files.attributesOfItem(atPath: url.path)[.size] as? Int) ?? -1 }
        let wanted = size(picture)
        return pictures(in: folder).first { size($0) == wanted && files.contentsEqual(atPath: $0.path, andPath: picture.path) }
    }

    private func files(of kind: Kind) -> [URL] {
        let added = Dictionary(uniqueKeysWithValues: Self.pictures(in: place(kind)).map { file in
            (file, (try? FileManager.default.attributesOfItem(atPath: file.path)[.modificationDate] as? Date) ?? .distantPast)
        })
        return added.sorted { $0.value == $1.value ? $0.key.path < $1.key.path : $0.value > $1.value }.map(\.key)
    }

    private static func pictures(in folder: URL) -> [URL] {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        return names.filter { !$0.hasPrefix(".") && kinds.contains(($0 as NSString).pathExtension.lowercased()) }.map { folder.appendingPathComponent($0) }
    }
}
