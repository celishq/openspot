import Foundation

public enum Icon: Hashable, Sendable {
    case symbol(String)
    case file(String)
    case image(String)
    case glyph(String)
    case color(String)
    case logo(Logo)

    private static let timelinePrefix = "timeline:"
    private static let pictures: Set<String> = ["png", "jpg", "jpeg", "gif", "heic", "tif", "tiff", "webp", "bmp", "pdf", "icns", "svg"]

    public init?(text: String?) {
        guard let given = text, !given.isEmpty else { return nil }
        let text = given.hasPrefix("~/") ? (given as NSString).expandingTildeInPath : given
        if text.hasPrefix(Self.timelinePrefix), text.count > Self.timelinePrefix.count {
            self = .image(text)
        } else if let hex = Self.hex(of: text) {
            self = .color(hex)
        } else if text.hasPrefix(Logo.prefix) {
            guard let logo = Logo(name: String(text.dropFirst(Logo.prefix.count))) else { return nil }
            self = .logo(logo)
        } else if WebPictures.isWeb(text) || Self.pictures.union(Thing.ContentType.video.endings).contains((text as NSString).pathExtension.lowercased()) {
            self = .image(text)
        } else if text.contains("/") || text.hasPrefix("~") {
            self = .file(text)
        } else if text.contains(where: \.isLetter), text.allSatisfy({ $0.isASCII && ($0.isLowercase || $0.isNumber || $0 == ".") }) {
            self = .symbol(text)
        } else {
            self = .glyph(text)
        }
    }

    var text: String {
        switch self {
        case .symbol(let text), .file(let text), .image(let text), .glyph(let text), .color(let text): text
        case .logo(let logo): logo.text
        }
    }

    public var symbol: String? {
        if case .symbol(let name) = self { name } else { nil }
    }

    public var file: String? {
        if case .file(let path) = self { path } else { nil }
    }

    public var timelineEntry: String? {
        image.flatMap { $0.hasPrefix(Self.timelinePrefix) ? String($0.dropFirst(Self.timelinePrefix.count)) : nil }
    }

    public var image: String? {
        if case .image(let path) = self { path } else { nil }
    }

    public var video: String? {
        image.flatMap { Thing.ContentType(ofPath: $0) == .video ? $0 : nil }
    }

    public var glyph: String? {
        if case .glyph(let text) = self { text } else { nil }
    }

    func placed(beside url: URL) -> Icon {
        switch self {
        case .file(let path): .file(SpotFile.path(path, beside: url))
        case .image(let path) where path.hasPrefix(Self.timelinePrefix): self
        case .image(let path): .image(SpotFile.path(path, beside: url))
        case .symbol, .glyph, .color, .logo: self
        }
    }

    private static func hex(of text: String) -> String? {
        guard text.first == "#", text.dropFirst().allSatisfy(\.isHexDigit) else { return nil }
        switch text.count {
        case 7: return text
        case 4: return "#" + text.dropFirst().map { "\($0)\($0)" }.joined()
        default: return nil
        }
    }

    public var color: String? {
        if case .color(let hex) = self { hex } else { nil }
    }

    public var logo: Logo? {
        if case .logo(let logo) = self { logo } else { nil }
    }

    public var fileIcon: FileIcon? {
        file.map(FileIcon.init(path:))
    }

    public var isPicture: Bool {
        switch self {
        case .file, .image, .logo: true
        case .symbol, .glyph, .color: false
        }
    }

    public var pictureID: String {
        if case .type(let suffix)? = fileIcon { "type:\(suffix)" } else { text }
    }
}
