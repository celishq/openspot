import Foundation

struct ThingFacts: Equatable, Sendable {
    static let audioSymbol = "waveform"

    let title: String
    let caption: String
    let picture: String?
    let spansHead: Bool
    var pixels: CGSize?

    init(_ value: Thing) {
        spansHead = value.type == .image || value.type == .video
        switch value.payload {
        case .url(let url):
            title = value.title ?? url
            caption = URL(string: url)?.host() ?? url
            picture = nil
        case .text(let words):
            let line = words.split(whereSeparator: \.isNewline).first.map(String.init) ?? words
            let count = words.split(whereSeparator: \.isWhitespace).count
            title = line
            caption = value.type == .color ? "Colour" : count == 1 ? "1 word" : "\(count) words"
            picture = value.type == .color ? line : nil
        case .files(let files):
            let paths = files.paths
            let folder = (((paths.first ?? "") as NSString).deletingLastPathComponent as NSString).lastPathComponent
            guard paths.count == 1, let path = paths.first else {
                title = "\(paths.count) files"
                caption = folder
                picture = nil
                return
            }
            let name = value.copy == nil ? (path as NSString).lastPathComponent : value.title ?? (path as NSString).lastPathComponent
            let ending = (path as NSString).pathExtension
            let nameShowsEnding = name.lowercased().hasSuffix(".\(ending.lowercased())")
            let kind: String? = value.type == .folder ? "Folder" : ending.isEmpty ? "File" : nameShowsEnding ? nil : ending.uppercased()
            picture = Self.picture(of: value)
            title = Self.middle(name, keeping: spansHead ? SpotTokens.menuHeadWideCharacters : SpotTokens.menuHeadCharacters)
            let stamp = files.stamp(of: path)
            pixels = stamp?.pixels
            let size = stamp?.size.map { $0.formatted(.byteCount(style: .file)) }
            let day = stamp?.modified.flatMap { Self.day($0) }
            caption = ((value.copy == nil ? [folder, kind] : [kind]) + [size, day]).compactMap { $0 }.joined(separator: " · ")
        }
    }

    static func day(_ date: Date, now: Date = Date(), calendar: Calendar = .current) -> String? {
        if calendar.isDate(date, inSameDayAs: now) { return nil }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: now), calendar.isDate(date, inSameDayAs: yesterday) { return "Yesterday" }
        let sameYear = calendar.component(.year, from: date) == calendar.component(.year, from: now)
        return sameYear ? date.formatted(.dateTime.month(.abbreviated).day()) : date.formatted(.dateTime.month(.abbreviated).day().year())
    }

    static func middle(_ text: String, keeping limit: Int) -> String {
        guard text.count > limit, limit > 1 else { return text }
        let tail = (limit - 1) / 2
        return String(text.prefix(limit - 1 - tail)) + "…" + String(text.suffix(tail))
    }

    private static func picture(of value: Thing) -> String? {
        if let thumbnail = value.copy?.thumbnail { return thumbnail.path }
        guard case .files(let files) = value.payload, let path = files.paths.first, value.copy == nil else { return nil }
        return Thing.ContentType(ofPath: path) == .audio ? audioSymbol : path
    }
}
